#' Extract specified agricultural community boundary data
#'
#' @description
#' `extract_boundary()` extracts subsets of agricultural community boundary data
#' returned by [read_boundary()] by municipality, former municipality, and/or
#' agricultural community.
#'
#' @param boundary
#'   Boundary data returned by [read_boundary()], or an [sf::sf()] object or
#'   list of such objects with ten-character region keys.
#' @param city
#'   A character vector of municipality names or local government codes used to
#'   identify target municipalities. If `NULL`, all municipalities are kept.
#' @param kcity
#'   A character vector of regular expression patterns used to match former
#'   municipality names in Japanese.
#' @param rcom
#'   A character vector of regular expression patterns used to match agricultural
#'   community names in Japanese.
#' @param layer
#'   Logical. If `TRUE`, return a list containing extracted agricultural community
#'   boundaries together with former municipality, municipality, and prefecture
#'   boundary layers.
#'
#' @details
#' Names are matched using the agricultural community reference year (`rcom_reference_year`)
#' recorded in `boundary`. Use boundaries from a single reference year. If no
#' reference year is recorded, the 2020 lookup is used for compatibility.
#' With no search criteria, all supplied boundaries are returned. For filtered
#' searches, a coarser boundary can match when its region has no finer boundaries
#' in the input. Aggregated layers retain a recorded year when the contributing
#' features agree on it.
#'
#' @returns
#'   If `layer = FALSE`, an [sf::sf()] object. If `layer = TRUE`, a named list of
#'   [sf::sf()] objects. The `city` and `kcity` layers contain a `flag` factor
#'   with value `1` for selected regions and `0` for context regions.
#'
#' @seealso [read_boundary()]
#'
#' @export
extract_boundary <- function(
  boundary,
  city = "",
  kcity = "",
  rcom = "",
  layer = FALSE
) {
  layers <- if (inherits(boundary, "sf")) list(boundary) else boundary
  if (!is.list(layers) || !length(layers) || !all(vapply(layers, inherits, logical(1), "sf"))) {
    stop("`boundary` must be an sf object or a non-empty list of sf objects.", call. = FALSE)
  }
  x <- dplyr::bind_rows(lapply(layers, normalize_fude_keys, source = "`boundary`"))

  known_years <- unique(stats::na.omit(x[["rcom_reference_year"]]))
  if (length(known_years) > 1L) {
    stop("Supply boundaries for a single agricultural community reference year.", call. = FALSE)
  }

  keep <- rep(TRUE, nrow(x))
  if (any(nzchar(c(city, kcity, rcom), keepNA = TRUE), na.rm = TRUE)) {
    reference_year <- if (length(known_years)) known_years[[1L]] else 2020L
    target_keys <- find_key(city = city, kcity = kcity, rcom = rcom, rcom_reference_year = reference_year)
    keep <- match_boundary_keys(x$key, target_keys)
  }
  if (!any(keep)) {
    stop("Can't find the target boundary.", call. = FALSE)
  }

  if (!isFALSE(layer)) {
    x <- sf::st_make_valid(x)
  }
  extracted <- x[keep, , drop = FALSE]
  if (isFALSE(layer)) {
    extracted <- sf::st_make_valid(extracted)
  }
  extracted <- extracted |>
    dplyr::arrange(.data$key) |>
    dplyr::mutate(
      dplyr::across(
        dplyr::any_of(c(
          "pref_name", "city_name", "kcity_name", "rcom_name",
          "pref_kana", "city_kana", "rcom_kana",
          "pref_romaji", "city_romaji", "rcom_romaji"
        )),
        ~ if (is.factor(.x)) droplevels(.x) else .x
      )
    ) |>
    add_xy()

  if (isFALSE(layer)) {
    message(nrow(extracted), " boundary features extracted.")
    return(extracted)
  }

  year_cols <- c("rcom_reference_year", "boundary_year")
  extracted_union <- extracted |>
    sf::st_union() |>
    sf::st_sf(geometry = _) |>
    dplyr::as_tibble() |>
    sf::st_as_sf() |>
    add_xy()
  for (column in intersect(year_cols, names(extracted))) {
    extracted_union[[column]] <- unique_boundary_year(extracted[[column]])
  }

  pref_map <- x |>
    dplyr::mutate(pref = substr(.data$key, 1L, 2L)) |>
    dplyr::group_by(.data$pref) |>
    dplyr::summarise(
      dplyr::across(dplyr::any_of(year_cols), unique_boundary_year),
      .groups = "drop"
    ) |>
    dplyr::left_join(fude::pref_code_table, by = "pref") |>
    add_xy()

  city_cols <- c(
    "pref_name", "city_name",
    "pref_kana", "city_kana",
    "pref_romaji", "city_romaji"
  )
  kcity_cols <- append(city_cols, "kcity_name", after = 2L)

  city_map <- aggregate_boundary_layer(x, extracted$key, 5L, city_cols)
  kcity_map <- aggregate_boundary_layer(x, extracted$key, 7L, kcity_cols)

  message(nrow(extracted), " boundary features extracted.")

  list(
    rcom = extracted,
    rcom_union = extracted_union,
    kcity = kcity_map,
    city = city_map,
    pref = pref_map
  )
}

match_boundary_keys <- function(
  keys,
  target_keys
) {
  city_codes <- substr(keys, 1L, 5L)
  kcity_codes <- substr(keys, 1L, 7L)
  city_level <- substr(keys, 6L, 10L) == "00000"
  kcity_level <- !city_level & substr(keys, 8L, 10L) == "000"
  rcom_level <- !city_level & !kcity_level

  kcity_match <- kcity_level & !kcity_codes %in% kcity_codes[rcom_level] &
    kcity_codes %in% substr(target_keys, 1L, 7L)
  city_match <- city_level & !city_codes %in% city_codes[!city_level] &
    city_codes %in% substr(target_keys, 1L, 5L)
  keys %in% target_keys | kcity_match | city_match
}

unique_boundary_year <- function(years) {
  known_years <- unique(years[!is.na(years)])
  if (length(known_years) == 1L) known_years else years[NA_integer_]
}

aggregate_boundary_layer <- function(
  data,
  selected_keys,
  code_length,
  name_cols
) {
  suffix <- strrep("0", 10L - code_length)
  selected <- paste0(substr(selected_keys, 1L, code_length), suffix)

  data |>
    dplyr::mutate(key = paste0(substr(.data$key, 1L, code_length), suffix)) |>
    dplyr::group_by(.data$key) |>
    dplyr::summarise(
      dplyr::across(dplyr::any_of(c("rcom_reference_year", "boundary_year")), unique_boundary_year),
      dplyr::across(
        dplyr::any_of(name_cols),
        \(col) dplyr::first(col[!is.na(col)])
      ),
      .groups = "drop"
    ) |>
    dplyr::mutate(flag = factor(as.integer(.data$key %in% selected), levels = 0:1)) |>
    add_xy()
}

find_pref_name <- function(
  city
) {
  city <- as.character(city)[1]

  if (grepl("^\\d{6}$", city)) {
    matching_idx <- which(fude::lg_code_table$lg_code == city)
    pref_kanji <- fude::lg_code_table$pref_kanji[matching_idx]
    city_kanji <- fude::lg_code_table$city_kanji[matching_idx]
  } else if (grepl("^[A-Za-z0-9, -]+$", city)) {
    matching_idx <- vapply(
      fude::pref_code_table$pref,
      \(x) grepl(x, city),
      logical(1)
    )

    if (sum(matching_idx) == 1) {
      pref_kanji <- fude::pref_code_table$pref_name[matching_idx]
      city_kanji <- toupper(gsub(
        paste0(get_pref_code(pref_kanji), "|,|\\s"),
        "",
        city
      ))
    } else {
      pref_kanji <- NULL
      city_kanji <- toupper(city)
    }
  } else {
    matching_idx <- vapply(
      fude::pref_code_table$pref_name,
      \(x) grepl(paste0("^", x), city),
      logical(1)
    )

    if (sum(matching_idx) == 1) {
      pref_kanji <- fude::pref_code_table$pref_name[matching_idx]
      city_kanji <- gsub(paste0("^", pref_kanji, "|\\s|\u3000"), "", city)
    } else {
      pref_kanji <- NULL
      city_kanji <- city
    }
  }

  return(list(pref = pref_kanji, city = city_kanji))
}

find_lg_code <- function(
  pref,
  city
) {
  if (is.null(pref)) {
    if (grepl("^[A-Z-]+$", city)) {
      if (grepl("-SHI|-KU|-CHO|-MACHI|-SON|-MURA", city, ignore.case = TRUE)) {
        matching_idx <- dplyr::filter(fude::lg_code_table, .data$romaji == city)
      } else {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          gsub("-SHI|-KU|-CHO|-MACHI|-SON|-MURA", "", .data$romaji) == city
        )
      }
    } else {
      if (grepl("(\u5e02|\u533a|\u753a|\u6751)$", city)) {
        matching_idx <- dplyr::filter(fude::lg_code_table, .data$city_kanji == city)
      } else {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          sub("(\u5e02|\u533a|\u753a|\u6751)$", "", .data$city_kanji) == city
        )
      }
    }

    if (nrow(matching_idx) > 1) {
      stop("Include the prefecture name in the argument `city`.")
    }
  } else {
    if (grepl("^[A-Z-]+$", city)) {
      if (grepl("-SHI|-KU|-CHO|-MACHI|-SON|-MURA", city, ignore.case = TRUE)) {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          .data$pref_kanji == pref & .data$romaji == city
        )
      } else {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          .data$pref_kanji == pref &
            gsub("-SHI|-KU|-CHO|-MACHI|-SON|-MURA", "", .data$romaji) == city
        )
      }
    } else {
      if (grepl("(\u5e02|\u533a|\u753a|\u6751)$", city)) {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          .data$pref_kanji == pref & .data$city_kanji == city
        )
      } else {
        matching_idx <- dplyr::filter(
          fude::lg_code_table,
          .data$pref_kanji == pref &
            sub("(\u5e02|\u533a|\u753a|\u6751)$", "", .data$city_kanji) == city
        )
      }
    }
  }

  matching_idx$lg_code
}

add_xy <- function(
  data
) {
  coords <- suppressWarnings(
    sf::st_coordinates(
      sf::st_centroid(data)
    )
  )

  data |>
    dplyr::mutate(
      x = coords[, "X"],
      y = coords[, "Y"]
    )
}
