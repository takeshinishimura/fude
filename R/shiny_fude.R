#' Prepare a Shiny Leaflet viewer for Fude Polygon data
#'
#' @description
#' `shiny_fude()` prepares a Shiny user interface and server function for
#' interactive visualization of Fude Polygon data with `leaflet` and `DT`.
#' The map supports polygon selection, optional agricultural community boundary
#' overlays, and a linked attribute table.
#'
#' @param data
#'   An [sf::sf()] object, a list of layers from [read_fude()], or a result from
#'   [combine_fude()]. Polygon layers must contain `polygon_uuid` and have a
#'   defined coordinate reference system. To display boundaries, supply the
#'   combined result or a list with `fude` and `rcom` elements.
#' @param height
#'   Height of the map passed to [leaflet::leafletOutput()].
#' @param rcom
#'   Logical. If `TRUE`, overlay agricultural community boundaries on the map.
#'
#' @details
#' Click a parcel to toggle its selection or select a row in the table to
#' highlight one parcel. The table shows the selected parcels, or all parcels
#' when the selection is empty. Use the Clear button to reset the selection.
#' Selection updates preserve the current map view.
#'
#' @returns
#'   A list with two elements: `ui`, a Shiny UI object, and `server`, a Shiny
#'   server function.
#'
#' @export
shiny_fude <- function(
  data,
  height = 1000,
  rcom = FALSE
) {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    stop("Package `shiny` is required for `shiny_fude()`.")
  }
  if (!requireNamespace("leaflet", quietly = TRUE)) {
    stop("Package `leaflet` is required for `shiny_fude()`.")
  }
  if (!requireNamespace("DT", quietly = TRUE)) {
    stop("Package `DT` is required for `shiny_fude()`.")
  }

  combined <- is.list(data) && !is.data.frame(data) && "fude" %in% names(data)
  layers <- if (combined) data[["fude"]] else data
  if (inherits(layers, "sf")) {
    layers <- list(layers)
  }
  if (!is.list(layers) || !length(layers) || !all(vapply(layers, inherits, logical(1), "sf"))) {
    stop("`data` must provide Fude Polygon layers as sf objects.", call. = FALSE)
  }
  validate_fude(layers)
  layers <- Filter(\(layer) nrow(layer) > 0L, layers)
  if (!length(layers)) {
    stop("No Fude polygons to display.", call. = FALSE)
  }

  data_rcom <- NULL
  if (isTRUE(rcom)) {
    if (!combined || !inherits(data[["rcom"]], "sf")) {
      stop("If `rcom = TRUE`, `data$rcom` must contain boundary data as an sf object.", call. = FALSE)
    }

    data_rcom <- data[["rcom"]]
    if (!("rcom" %in% names(data_rcom))) {
      stop("`data$rcom` must contain an `rcom` column.", call. = FALSE)
    }
    data_rcom <- transform_fude_crs(data_rcom, 4326)
  }

  polygon_geometry <- do.call(c, unname(lapply(layers, function(layer) {
    transform_fude_crs(sf::st_geometry(layer), 4326)
  })))
  table_data <- dplyr::bind_rows(lapply(layers, function(layer) {
    attributes <- sf::st_drop_geometry(layer)
    attributes <- attributes[!vapply(attributes, inherits, logical(1), "sfc")]
    attributes$polygon_uuid <- as.character(attributes$polygon_uuid)
    if (!("rcom_name" %in% names(attributes))) {
      attributes$rcom_name <- attributes$polygon_uuid
    }
    dplyr::mutate(
      attributes,
      dplyr::across(dplyr::where(\(x) inherits(x, "units")), as.numeric)
    )
  }))

  parcel_ids <- paste0("parcel-", seq_len(nrow(table_data)))
  parcel_labels <- as.character(table_data$rcom_name)
  missing_labels <- is.na(parcel_labels) | !nzchar(parcel_labels)
  parcel_labels[missing_labels] <- table_data$polygon_uuid[missing_labels]

  build_map <- function() {
    map <- leaflet::leaflet(
      options = leaflet::leafletOptions(
        zoomControl = TRUE,
        dragging = TRUE,
        minZoom = 6,
        maxZoom = 18
      )
    )

    if (!is.null(data_rcom) && nrow(data_rcom) > 0L) {
      boundary_labels <- if ("rcom_name" %in% names(data_rcom)) data_rcom$rcom_name else data_rcom$rcom
      map <- map |>
        leaflet::addPolygons(
          data = data_rcom,
          layerId = paste0("boundary-", seq_len(nrow(data_rcom))),
          label = as.character(boundary_labels),
          fillColor = "gray",
          color = "black",
          weight = 2,
          fillOpacity = 0
        )
    }

    map |>
      leaflet::addPolygons(
        data = polygon_geometry,
        layerId = parcel_ids,
        label = parcel_labels,
        color = "black",
        fillColor = "steelblue",
        weight = 2,
        fillOpacity = 0.1,
        highlightOptions = leaflet::highlightOptions(
          fillOpacity = 1,
          bringToFront = TRUE
        )
      )
  }

  ui <- shiny::fluidPage(
    shiny::tags$head(
      shiny::tags$style(
        shiny::HTML(
          ".leaflet-container { background: none; }
          .well { background: none; }"
        )
      )
    ),
    shiny::titlePanel("Fude Polygon"),
    shiny::sidebarLayout(
      shiny::sidebarPanel(
        leaflet::leafletOutput("mapfilter", height = height),
        shiny::actionButton("clear_selection", "Clear")
      ),
      shiny::mainPanel(
        DT::DTOutput("table")
      )
    )
  )

  server <- function(input, output, session) {
    selected <- shiny::reactiveVal(integer())
    visible_rows <- shiny::reactive({
      rows <- selected()
      if (length(rows)) sort(rows) else seq_len(nrow(table_data))
    })

    output$mapfilter <- leaflet::renderLeaflet(build_map())

    shiny::observeEvent(selected(), {
      proxy <- leaflet::leafletProxy("mapfilter", session) |>
        leaflet::clearGroup("selection")
      rows <- selected()
      if (length(rows)) {
        leaflet::addPolygons(
          proxy,
          data = polygon_geometry[rows],
          group = "selection",
          color = "black",
          fillColor = "steelblue",
          weight = 2,
          fillOpacity = 1,
          options = leaflet::pathOptions(interactive = FALSE)
        )
      }
    }, ignoreInit = TRUE)

    shiny::observeEvent(input$mapfilter_shape_click, {
      row <- match(input$mapfilter_shape_click$id, parcel_ids)
      if (length(row) == 1L && !is.na(row)) {
        rows <- selected()
        selected(if (row %in% rows) setdiff(rows, row) else c(rows, row))
      }
    })

    output$table <- DT::renderDT({
      DT::datatable(
        table_data[visible_rows(), , drop = FALSE],
        selection = "single",
        filter = "top",
        extensions = "Buttons",
        options = list(
          pageLength = 25,
          dom = "Blfrtip",
          buttons = list(
            c("csv", "excel"),
            I("colvis")
          )
        )
      )
    })

    shiny::observeEvent(input$table_rows_selected, {
      row <- visible_rows()[input$table_rows_selected]
      if (length(row) == 1L && !is.na(row)) {
        selected(row)
      }
    })

    shiny::observeEvent(input$clear_selection, {
      selected(integer())
    })
  }

  list(ui = ui, server = server)
}
