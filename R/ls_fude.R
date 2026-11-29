#' List the contents of Fude Polygon data
#'
#' @description
#' `ls_fude()` summarizes the contents of a Fude Polygon data object returned by
#' [read_fude()]. It reports the data name, issue year, agricultural community
#' reference year (`rcom_year`), local government code, prefecture and
#' municipality names, and number of records.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()].
#'
#' @returns
#'   A data frame with one row per combination of data name, issue year,
#'   agricultural community reference year, and local government code. An
#'   unavailable reference year is reported as `NA`.
#'
#' @seealso [read_fude()]
#'
#' @export
ls_fude <- function(
  data
) {
  validate_fude(data)

  layers <- normalize_fude_layers(data)
  layer_names <- names(layers)
  if (is.null(layer_names)) {
    layer_names <- rep(NA_character_, length(layers))
  }

  x <- Map(process_ls_fude, layers, layer_names) |>
    dplyr::bind_rows() |>
    dplyr::arrange(.data$name, .data$issue_year, .data$rcom_year, .data$local_government_cd) |>
    dplyr::relocate("n", .after = "city_romaji")

  return(x)
}

process_ls_fude <- function(
  data,
  name = NA_character_
) {
  data <- sf::st_drop_geometry(data)
  data$name <- rep(name, nrow(data))
  reference_year <- data[["rcom_year"]]
  data$rcom_year <- if (is.null(reference_year)) {
    rep(NA_integer_, nrow(data))
  } else {
    as.integer(as.character(reference_year))
  }

  data |>
    dplyr::count(
      .data$name,
      .data$issue_year,
      .data$rcom_year,
      .data$local_government_cd,
      name = "n"
    ) |>
    dplyr::mutate(
      pref_name = fude::pref_code_table$pref_name[
        match(
          substr(.data$local_government_cd, 1, 2),
          fude::pref_code_table$pref
        )
      ],
      city_name = get_lg_name(.data$local_government_cd, romaji = NULL),
      city_romaji = get_lg_name(.data$local_government_cd, romaji = "title")
    )
}
