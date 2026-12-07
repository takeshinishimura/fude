#' List the contents of Fude Polygon data
#'
#' @description
#' `ls_fude()` summarizes the contents of a Fude Polygon data object returned by
#' [read_fude()]. It reports the data name, issue year, agricultural community
#' reference year (`rcom_reference_year`), local government code, prefecture and
#' municipality names, and number of records.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()], or a data frame or
#'   list of data frames with a `polygon_uuid` column.
#'
#' @returns
#'   A data frame with one row per combination of data name, issue year,
#'   agricultural community reference year, and local government code. The
#'   `n_parcels` column gives the number of records. Missing years and local
#'   government codes are reported as `NA` using the recorded columns only.
#'
#' @seealso [read_fude()]
#'
#' @export
ls_fude <- function(
  data
) {
  validate_fude(data)

  layers <- if (is.data.frame(data)) list(data) else data
  layer_names <- names(layers)
  if (is.null(layer_names)) {
    layer_names <- rep(NA_character_, length(layers))
  }

  x <- Map(process_ls_fude, layers, layer_names) |>
    dplyr::bind_rows() |>
    dplyr::arrange(.data$name, .data$issue_year, .data$rcom_reference_year, .data$local_government_cd)

  return(x)
}

process_ls_fude <- function(
  data,
  name = NA_character_
) {
  data <- sf::st_drop_geometry(data)
  n <- nrow(data)
  data$name <- rep(name, n)
  data$issue_year <- fill_missing_fude_year(data[["issue_year"]], NA_integer_, n)
  data$rcom_reference_year <- fill_missing_fude_year(data[["rcom_reference_year"]], NA_integer_, n)
  codes <- rep_len(fude_to_lg_code(data), n)
  data$local_government_cd <- dplyr::na_if(trimws(codes, whitespace = "[\\h\\v]"), "")

  data |>
    dplyr::count(
      .data$name,
      .data$issue_year,
      .data$rcom_reference_year,
      .data$local_government_cd,
      name = "n_parcels"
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
