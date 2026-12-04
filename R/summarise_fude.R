#' Summarise Fude polygons by region
#'
#' @param data The list returned by [combine_fude()] or [read_fude()], or a
#'   single `sf` layer of Fude polygons. Input without a boundary join must
#'   contain a valid agricultural community `key` for every parcel.
#' @param level The level to summarise. Choose `"rcom"` for agricultural
#'   communities, `"kcity"` for former municipalities, `"city"` for
#'   municipalities, or `"pref"` for prefectures.
#' @param name_style Name styles to include. Use `"all"` (the default), or
#'   one or more of `"kanji"`, `"kana"`, and `"romaji"`. Former municipality
#'   names are always included as `kcity_name` when the selected level
#'   includes them.
#' @param by_land_type If `TRUE`, also group by `land_type`. Missing values
#'   form a separate group. A `land_type` column is required in this case.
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
#' A legacy parcel crossing boundaries is counted once in the community to
#' which [combine_fude()] assigned it. Its area is apportioned using the
#' intersection geometries in `fude_split`. A region may therefore have a
#' positive total area and zero assigned parcels. Parcels matched by `key`
#' contribute their full area to the matched region.
#'
#' @returns
#' A data frame with one row per region, `issue_year`, and `rcom_reference_year`, and per
#' `land_type` when requested. `rcom_reference_year` is the reference year of the boundaries
#' for [combine_fude()] input or the parcels for [read_fude()] input. It is `NA`
#' if unavailable. `key` gives the ten-character region code, padded with
#' zeros at coarser levels. `pref` gives the two-character prefecture code.
#' The regional name columns extend through the selected level and have
#' suffixes `_name` (kanji), `_kana`, and `_romaji`.
#' `n_parcels` counts original parcels. `total_area_ha` reports the total
#' polygon area in hectares. `median_parcel_area_a` uses the full areas of
#' the original parcels counted in each group, in ares. Groups with no
#' assigned parcels have an `NA` median.
#'
#' @seealso [combine_fude()], [read_fude()], [ls_fude()]
#' @export
summarise_fude <- function(
  data,
  level = c("rcom", "kcity", "city", "pref"),
  name_style = "all",
  by_land_type = FALSE
) {
  level <- match.arg(level)
  name_style <- match.arg(name_style, c("all", "kanji", "kana", "romaji"), several.ok = TRUE)
  if (!is.logical(by_land_type) || length(by_land_type) != 1L || is.na(by_land_type)) {
    stop("`by_land_type` must be TRUE or FALSE.", call. = FALSE)
  }
  combined <- is.list(data) && inherits(data[["fude"]], "sf") && inherits(data[["rcom"]], "sf")
  if (combined) {
    input <- fude_summary_combined(data, by_land_type)
    rows <- input$rows
  } else {
    rows <- fude_summary_read(data, by_land_type)
  }

  levels <- c(pref = 2L, city = 5L, kcity = 7L, rcom = 10L)
  width <- levels[[level]]
  if ((width >= 7L && any(substr(rows$key, 6L, 10L) == "00000")) ||
      (width == 10L && any(substr(rows$key, 8L, 10L) == "000"))) {
    stop("`data` contains parcels assigned at a coarser level. Choose a coarser `level`.", call. = FALSE)
  }
  region_key <- function(key) {
    paste0(substr(key, 1L, width), strrep("0", 10L - width), recycle0 = TRUE)
  }

  region_id <- c("key", "rcom_reference_year")
  groups <- c("key", "issue_year", "rcom_reference_year", if (by_land_type) "land_type")
  summary <- rows |>
    dplyr::mutate(key = region_key(.data$key)) |>
    dplyr::group_by(dplyr::across(dplyr::all_of(groups))) |>
    dplyr::summarise(
      n_parcels = sum(!is.na(.data$parcel_area_m2)),
      total_area_ha = sum(.data$area_m2) / 10000,
      median_parcel_area_a = stats::median(.data$parcel_area_m2, na.rm = TRUE) / 100,
      .groups = "drop"
    )

  regions <- names(levels)[seq_len(match(level, names(levels)))]
  suffixes <- c(kanji = "name", kana = "kana", romaji = "romaji")
  if (!"all" %in% name_style) {
    suffixes <- suffixes[names(suffixes) %in% name_style]
  }
  name_columns <- unlist(lapply(regions, \(region) {
    paste0(region, "_", if (region == "kcity") "name" else suffixes)
  }), use.names = FALSE)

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

  summary |>
    dplyr::left_join(region_names, by = region_id) |>
    dplyr::mutate(pref = substr(.data$key, 1L, 2L)) |>
    dplyr::relocate(dplyr::all_of(c("key", "pref", name_columns, "issue_year", "rcom_reference_year")))
}

fude_summary_combined <- function(data, by_land_type) {
  boundary <- normalize_fude_keys(sf::st_drop_geometry(data[["rcom"]]), "`data$rcom`")
  reference_year <- unique(stats::na.omit(boundary[["rcom_reference_year"]]))
  if (length(reference_year) > 1L) {
    stop("Supply boundaries for a single agricultural community reference year.", call. = FALSE)
  }
  reference_year <- reference_year[1L]
  if (is.null(reference_year)) {
    reference_year <- NA_integer_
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
    parcel_attributes <- parcels[c(parcel_id, if (by_land_type) "land_type")]
    pieces <- dplyr::inner_join(pieces, parcel_attributes, by = parcel_id, unmatched = c("error", "drop"))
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
  rows$rcom_reference_year <- rep(reference_year, nrow(rows))
  boundary$rcom_reference_year <- rep(reference_year, nrow(boundary))
  list(rows = rows, boundary = boundary)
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

    parcels <- fude_summary_rows(layer, "`data`", by_land_type)
    parcels$rcom_reference_year <- fill_missing_fude_year(layer[["rcom_reference_year"]], NA_integer_, nrow(layer))
    parcels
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
  rows$area_m2 <- if (nrow(rows)) as.numeric(fude_polygon_area(sf::st_geometry(layer))) else numeric()
  if (any(!is.finite(rows$area_m2))) {
    stop("Could not calculate all polygon areas in ", source, ".", call. = FALSE)
  }
  rows
}
