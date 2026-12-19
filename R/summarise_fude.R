#' Summarise Fude polygons by region
#'
#' @param data The list returned by [combine_fude()] or [read_fude()], or a
#'   single `sf` layer of Fude polygons. Input without a boundary join must
#'   contain a valid agricultural community `key` for every parcel.
#' @param file For tree output, a file path for UTF-8 text. If `NULL`, print
#'   to the console. An existing file at the specified path is overwritten.
#' @param level The level to summarise. Choose `"rcom"` for agricultural
#'   communities, `"kcity"` for former municipalities, `"city"` for
#'   municipalities, or `"pref"` for prefectures.
#' @param name_style Name styles to include. Use `"all"` (the default), or
#'   one or more of `"kanji"`, `"kana"`, and `"romaji"`. Former municipality
#'   names are always included as `kcity_name` when the selected level
#'   includes them.
#' @param format Choose `"tree"` (the default) or `"table"`.
#' @param by_land_type If `TRUE`, also group by `land_type`. Missing values
#'   form a separate group. A `land_type` column is required in this case.
#' @param show_year In the tree, show the issue year and the agricultural
#'   community reference years for the parcels and, for combined input, the
#'   boundaries. A shared reference year appears once. Different reference
#'   years appear together with the parcel year first and the boundary year
#'   second, each labelled. If `FALSE`, retain only the years that vary across trees.
#' @param show_key In the tree, show region codes after names. A region without
#'   a name uses its code as its label.
#' @param show_count In the tree, append `/ ...` to region labels to show the
#'   number of distinct regions at the next level. Zero counts are omitted.
#' @param ascii If `TRUE`, use ASCII branch markers in the tree.
#' @param max_lines The maximum number of tree lines displayed in the console.
#'   File output and the returned character vector contain the full tree.
#'
#' @details
#' The summary covers the supplied parcels. For a subset of communities,
#' higher-level totals cover that subset. Each original parcel is identified by
#' `polygon_uuid` within its issue and reference years.
#'
#' For input from [read_fude()], municipality and community names are looked up
#' by `key` and `rcom_reference_year` in the package's tables. Prefecture names at
#' `level = "pref"` are looked up by prefecture code. An unavailable or
#' ambiguous name is returned as `NA`. Use [combine_fude()] first for parcels
#' without keys.
#'
#' For a full [combine_fude()] result, region names come from `data$rcom`.
#' The parcel reference year is retained alongside the reference year of those
#' boundaries. For an individual `sf` layer such as `data$fude`, names are
#' looked up using the reference year in that layer, as for [read_fude()] input.
#'
#' A legacy parcel crossing boundaries is counted once in the community to
#' which [combine_fude()] assigned it. Its area is apportioned using the
#' intersection geometries in `fude_split`. A region may therefore have a
#' positive total area and zero assigned parcels. Parcels matched by `key`
#' contribute their full area to the matched region.
#'
#' With `format = "tree"`, each branch displays its parcel count and total area
#' in hectares. `level` sets the deepest visible regional level. Child counts
#' include regions immediately below that level. Separate trees are shown for
#' each combination of issue year, reference year, and land type when requested.
#'
#' @returns
#' A data frame with one row per region, `issue_year`, and `rcom_reference_year`,
#' and per `land_type` when requested. `rcom_reference_year` is the reference year
#' recorded for the parcel key. For a full [combine_fude()] result,
#' `boundary_rcom_reference_year` gives the reference year of `data$rcom`. An
#' unavailable year is `NA`. `key` gives the ten-character region code,
#' padded with zeros at coarser levels. `pref` gives the two-character prefecture
#' code.
#' The regional name columns extend through the selected level and have
#' suffixes `_name` (kanji), `_kana`, and `_romaji`.
#' `count` counts distinct regions at the next level represented by the input
#' parcels in each group. `n_parcels` counts original parcels. `total_area_ha` reports the total
#' polygon area in hectares. `median_parcel_area_a` uses the full areas of
#' the original parcels counted in each group, in ares. Groups with no
#' assigned parcels have an `NA` median.
#' With `format = "tree"`, invisibly returns a character vector containing
#' one element per line of the full tree.
#'
#' @seealso [combine_fude()], [read_fude()], [ls_fude()], [summarise_boundary()]
#' @export
summarise_fude <- function(
  data,
  file = NULL,
  level = c("rcom", "kcity", "city", "pref"),
  name_style = "all",
  format = c("tree", "table"),
  by_land_type = FALSE,
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
) {
  level <- match.arg(level)
  format <- match.arg(format)
  levels <- c(pref = 2L, city = 5L, kcity = 7L, rcom = 10L)
  level_index <- match(level, names(levels))
  regions <- names(levels)[seq_len(level_index)]
  name_columns <- unlist(region_name_columns(regions, name_style), use.names = FALSE)
  if (!is.logical(by_land_type) || length(by_land_type) != 1L || is.na(by_land_type)) {
    stop("`by_land_type` must be TRUE or FALSE.", call. = FALSE)
  }
  if (format == "tree") {
    validate_region_tree_output(file, max_lines)
  }
  combined <- is.list(data) && inherits(data[["fude"]], "sf") && inherits(data[["rcom"]], "sf")
  if (combined) {
    input <- fude_summary_combined(data, by_land_type)
    rows <- input$rows
  } else {
    rows <- fude_summary_read(data, by_land_type)
  }

  width <- levels[[level]]
  if ((width >= 7L && any(substr(rows$key, 6L, 10L) == "00000")) ||
      (width == 10L && any(substr(rows$key, 8L, 10L) == "000"))) {
    stop("`data` contains parcels assigned at a coarser level. Choose a coarser `level`.", call. = FALSE)
  }
  region_key <- function(key) {
    paste0(substr(key, 1L, width), strrep("0", 10L - width), recycle0 = TRUE)
  }

  region_id <- if (combined) "key" else c("key", "rcom_reference_year")
  groups <- c("key", "issue_year", "rcom_reference_year", if (by_land_type) "land_type")
  rows$child_key <- rep(NA_character_, nrow(rows))
  if (level_index < length(levels)) {
    has_child <- substr(rows$key, width + 1L, 10L) != strrep("0", 10L - width)
    rows$child_key[has_child] <- substr(rows$key[has_child], 1L, levels[[level_index + 1L]])
  }
  summary <- rows |>
    dplyr::mutate(key = region_key(.data$key)) |>
    dplyr::group_by(dplyr::across(dplyr::all_of(groups))) |>
    dplyr::summarise(
      count = dplyr::n_distinct(.data$child_key, na.rm = TRUE),
      n_parcels = sum(!is.na(.data$parcel_area_m2)),
      total_area_ha = sum(.data$area_m2) / 10000,
      median_parcel_area_a = stats::median(.data$parcel_area_m2, na.rm = TRUE) / 100,
      .groups = "drop"
    )

  if (combined) {
    labels <- input$boundary |>
      dplyr::filter(.data$key %in% rows$key) |>
      dplyr::mutate(key = region_key(.data$key))
  } else {
    labels <- fude_summary_lookup_names(summary, level, name_columns)
  }
  for (column in setdiff(name_columns, names(labels))) {
    labels[[column]] <- rep(NA_character_, nrow(labels))
  }
  region_names <- labels |>
    dplyr::group_by(dplyr::across(dplyr::all_of(region_id))) |>
    dplyr::summarise(
      dplyr::across(dplyr::all_of(name_columns), \(name) {
        name <- as.character(name)
        if (combined && endsWith(dplyr::cur_column(), "_name")) {
          resolve_boundary_attribute(name)
        } else {
          unique_fude_summary_name(name)
        }
      }),
      .groups = "drop"
    )

  result <- summary |>
    dplyr::left_join(region_names, by = region_id) |>
    dplyr::mutate(pref = substr(.data$key, 1L, 2L)) |>
    dplyr::relocate(dplyr::all_of(c("key", "pref", name_columns, "issue_year", "rcom_reference_year")))
  if (combined) {
    result <- dplyr::mutate(
      result, boundary_rcom_reference_year = input$boundary_rcom_reference_year,
      .after = "rcom_reference_year"
    )
  }

  if (format == "tree") {
    lines <- fude_summary_tree(
      result, levels[regions], name_columns, by_land_type, ascii,
      show_year, show_key, show_count
    )
    return(write_region_tree(lines, file, max_lines))
  }
  result
}

fude_summary_tree <- function(
  summary, widths, name_columns, by_land_type, ascii, show_year, show_key, show_count
) {
  if (!nrow(summary)) {
    return(character())
  }

  name_by_region <- split(name_columns, sub("_[^_]+$", "", name_columns))
  group_rows <- function(rows, level) {
    split(rows, substr(summary$key[rows], 1L, widths[[level]]))
  }
  label_region <- function(rows, level, code, child_count) {
    columns <- name_by_region[[names(widths)[[level]]]]
    labels <- vapply(columns, \(column) unique_fude_summary_name(summary[[column]][rows]), character(1))
    labels <- unique(labels[!is.na(labels)])
    key_label <- if (show_key || !length(labels)) paste0("[", code, "]")
    label <- paste(c(labels, key_label), collapse = " ")
    n <- sum(summary$n_parcels[rows])
    parcel_label <- sprintf(ngettext(n, "%d parcel", "%d parcels"), n)
    area <- sum(summary$total_area_ha[rows])
    rounded_area <- round(area, 4L)
    area_label <- if (area > 0 && rounded_area == 0) {
      "<0.0001"
    } else {
      format(rounded_area, trim = TRUE, scientific = FALSE, decimal.mark = ".")
    }
    label <- paste0(label, " (", parcel_label, ", ", area_label, " ha)")
    if (show_count) {
      if (level == length(widths)) {
        child_count <- summary$count[rows[[1L]]]
      }
      if (child_count > 0L) {
        label <- paste0(label, " / ", child_count)
      }
    }
    label
  }

  boundary_column <- "boundary_rcom_reference_year"
  year_columns <- intersect(c("issue_year", "rcom_reference_year", boundary_column), names(summary))
  group_columns <- c(year_columns, if (by_land_type) "land_type")
  heading_years <- if (show_year) {
    year_columns
  } else {
    year_columns[vapply(summary[year_columns], \(years) length(unique(years)) > 1L, logical(1))]
  }
  heading_columns <- c(heading_years, if (by_land_type) "land_type")
  groups <- dplyr::group_by(summary, dplyr::across(dplyr::all_of(group_columns)))
  unlist(lapply(dplyr::group_rows(groups), function(rows) {
    title <- "Fude Polygon"
    if (length(heading_columns)) {
      values <- vapply(summary[heading_columns], \(column) as.character(column[rows[1L]]), character(1))
      values[is.na(values) | !nzchar(values)] <- "unknown"
      if (boundary_column %in% names(values)) {
        parcel_year <- values[["rcom_reference_year"]]
        boundary_year <- values[[boundary_column]]
        if (parcel_year != boundary_year) {
          values[["rcom_reference_year"]] <- paste0(parcel_year, " [fude], ", boundary_year, " [boundary]")
        }
        values <- values[names(values) != boundary_column]
      }
      heading <- paste(names(values), values, sep = " = ", collapse = ", ")
      title <- paste0(title, " (", heading, ")")
    }
    c(title, draw_region_tree(rows, seq_along(widths), group_rows, label_region, ascii))
  }), use.names = FALSE)
}

fude_summary_combined <- function(data, by_land_type) {
  boundary <- normalize_fude_keys(sf::st_drop_geometry(data[["rcom"]]), "`data$rcom`")
  reference_year <- unique(stats::na.omit(as.integer(as.character(boundary[["rcom_reference_year"]]))))
  if (length(reference_year) > 1L) {
    stop("Supply boundaries for a single agricultural community reference year.", call. = FALSE)
  }

  parcels <- fude_summary_rows(data[["fude"]], "`data$fude`", by_land_type)
  parcel_id <- c("issue_year", "polygon_uuid")
  if (anyDuplicated(parcels[parcel_id])) {
    stop("`data$fude` must contain unique `polygon_uuid` values within each `issue_year`.", call. = FALSE)
  }
  parcels$parcel_area_m2 <- parcels$area_m2

  pieces <- data[["fude_split"]]
  if (!is.null(pieces)) {
    pieces <- fude_summary_rows(pieces, "`data$fude_split`", by_land_type = FALSE)
    parcel_attributes <- parcels[c(parcel_id, "rcom_reference_year", if (by_land_type) "land_type")]
    pieces <- pieces |>
      dplyr::select(-dplyr::all_of("rcom_reference_year")) |>
      dplyr::inner_join(parcel_attributes, by = parcel_id, unmatched = c("error", "drop"))
    parcels <- dplyr::left_join(
      parcels,
      dplyr::distinct(pieces[parcel_id]) |> dplyr::mutate(is_split = TRUE),
      by = parcel_id
    )
    parcels$area_m2[!is.na(parcels$is_split)] <- 0
    parcels$is_split <- NULL
  }

  rows <- dplyr::bind_rows(parcels, pieces)
  if (any(!rows$key %in% boundary$key)) {
    stop("Every parcel key must match a boundary key in `data$rcom`.", call. = FALSE)
  }
  list(rows = rows, boundary = boundary, boundary_rcom_reference_year = reference_year[1L])
}

fude_summary_read <- function(data, by_land_type) {
  layers <- if (inherits(data, "sf")) list(data) else data
  if (!is.list(layers) || !length(layers) || !all(vapply(layers, inherits, logical(1), "sf"))) {
    stop("`data` must contain Fude Polygon data from `read_fude()` or `combine_fude()`.", call. = FALSE)
  }

  layers <- normalize_fude_layers(lapply(layers, standardize_fude_key_column))
  rows <- lapply(layers, function(layer) {
    key <- layer[["key"]]
    if (is.null(key) || any(is.na(key) | !nzchar(trimws(as.character(key), whitespace = "[\\h\\v]")))) {
      stop("Every parcel needs a community `key`. Use `combine_fude()` for parcels without keys.", call. = FALSE)
    }

    fude_summary_rows(layer, "`data`", by_land_type)
  }) |>
    dplyr::bind_rows()

  if (anyDuplicated(rows[c("issue_year", "rcom_reference_year", "polygon_uuid")])) {
    stop("`data` must contain unique `polygon_uuid` values within each issue and reference year.", call. = FALSE)
  }
  rows$parcel_area_m2 <- rows$area_m2
  rows
}

fude_summary_lookup_names <- function(summary, level, name_columns) {
  regions <- dplyr::distinct(summary, .data$key, .data$rcom_reference_year)
  if (level == "pref") {
    prefectures <- fude::pref_code_table |>
      dplyr::mutate(key = paste0(.data$pref, "00000000")) |>
      dplyr::select(dplyr::all_of(c("key", name_columns)))
    return(dplyr::left_join(regions, prefectures, by = "key"))
  }

  tables <- switch(
    level,
    rcom = list(years = fude::rcom_year_id, names = fude::rcom_id_table),
    kcity = list(years = fude::kcity_year_id, names = fude::kcity_id_table),
    city = list(years = fude::city_year_id, names = fude::city_id_table)
  )
  matching_names <- tables$names |>
    dplyr::filter(.data$key %in% regions$key) |>
    dplyr::select(dplyr::all_of(c("id", "key", name_columns)))

  dplyr::inner_join(tables$years, matching_names, by = "id") |>
    dplyr::semi_join(regions, by = c("key", "rcom_reference_year"), na_matches = "never")
}

unique_fude_summary_name <- function(names) {
  known <- unique(names[!is.na(names) & nzchar(names)])
  if (length(known) == 1L) known else NA_character_
}

fude_summary_rows <- function(layer, source, by_land_type) {
  columns <- c("key", "issue_year", "polygon_uuid", if (by_land_type) "land_type")
  if (!inherits(layer, "sf") || !all(columns %in% names(layer))) {
    stop(source, " must be an sf object with columns: ", paste(columns, collapse = ", "), ".", call. = FALSE)
  }
  if (any(is.na(layer$polygon_uuid) | !nzchar(trimws(layer$polygon_uuid)))) {
    stop(source, " must contain a `polygon_uuid` for each parcel.", call. = FALSE)
  }
  if (is.na(sf::st_crs(layer))) {
    stop(source, " must have a defined CRS.", call. = FALSE)
  }

  rows <- sf::st_drop_geometry(layer)[columns] |>
    normalize_fude_keys(source)
  rows$rcom_reference_year <- fill_missing_fude_year(layer[["rcom_reference_year"]], NA_integer_, nrow(layer))
  rows$area_m2 <- if (nrow(rows)) as.numeric(fude_polygon_area(sf::st_geometry(layer))) else numeric()
  if (any(!is.finite(rows$area_m2))) {
    stop("Could not calculate all polygon areas in ", source, ".", call. = FALSE)
  }
  rows
}
