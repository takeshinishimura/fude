#' List the contents of Fude Polygon data
#'
#' @description
#' `ls_fude()` summarizes the contents of a Fude Polygon data object returned by
#' [read_fude()]. It reports the data name, issue year, local government code,
#' number of records, and corresponding prefecture and municipality names.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()].
#'
#' @returns
#'   A data frame with one row per combination of data name, issue year, and local
#'   government code.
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
    dplyr::arrange(.data$name, .data$issue_year, .data$local_government_cd)

  return(x)
}

process_ls_fude <- function(
  data,
  name = NA_character_
) {
  data |>
    sf::st_set_geometry(NULL) |>
    dplyr::mutate(name = name) |>
    dplyr::count(
      .data$name,
      .data$issue_year,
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
