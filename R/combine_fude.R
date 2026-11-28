#' Combine Fude Polygon data with agricultural community boundary data
#'
#' @description
#' `combine_fude()` combines Fude Polygon data with agricultural community
#' boundary data and returns the polygons associated with the specified
#' municipality, former municipality, and/or agricultural community.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()].
#' @param boundary
#'   Agricultural community boundary data returned by [get_boundary()].
#'   Both datasets must use the same defined coordinate reference system.
#' @param city
#'   A character vector of municipality names or local government codes used to
#'   identify target municipalities. If `NULL`, all municipalities are kept.
#' @param kcity
#'   A character vector of regular expression patterns used to match former
#'   municipality names in Japanese.
#' @param rcom
#'   A character vector of regular expression patterns used to match agricultural
#'   community names in Japanese.
#' @param year
#'   Numeric scalar or `NULL`. If supplied, keep only polygons released in that
#'   year. For polygons without community keys, specify a year if multiple
#'   release years match the target municipality.
#'
#' @details
#' Polygons with agricultural community keys are matched to the selected
#' boundaries by `key`. If the matched polygons and boundaries have different
#' known reference years, the function warns and returns the matches. The same
#' key can refer to different communities across reference years.
#' An error is raised if the input has keyed polygons, but none of the polygons
#' match the selected boundaries.
#'
#' @returns
#'   A named list of [sf::sf()] objects.
#'
#' @seealso [read_fude()], [get_boundary()]
#'
#' @examplesIf interactive()
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path)
#' b <- get_boundary(d)
#' db <- combine_fude(d, b, "\u677e\u5c71\u5e02", "\u57ce\u6771", year = 2022)
#'
#' @export
combine_fude <- function(
  data,
  boundary,
  city,
  kcity = "",
  rcom = "",
  year = NULL
) {
  validate_fude(data)

  if (!is.null(year) && (!is.numeric(year) || length(year) != 1L || !is.finite(year))) {
    stop("`year` must be a single issue year or NULL.", call. = FALSE)
  }

  x <- fude_by_issue_year(data, year)
  if (nrow(x) == 0L) {
    msg <- if (is.null(year)) "No Fude polygons found." else paste("No Fude polygons found for issue year", year)
    stop(msg, call. = FALSE)
  }

  boundary_all <- dplyr::bind_rows(boundary)

  polygon_crs <- sf::st_crs(x)
  boundary_crs <- sf::st_crs(boundary_all)
  if (is.na(polygon_crs) || is.na(boundary_crs)) {
    stop("Both `data` and `boundary` must have a defined CRS.", call. = FALSE)
  }
  if (polygon_crs != boundary_crs) {
    stop("CRS of `data` and `boundary` are inconsistent.", call. = FALSE)
  }

  extracted <- extract_boundary(
    boundary = boundary_all,
    city = city,
    kcity = kcity,
    rcom = rcom,
    layer = TRUE
  )
  rcom_boundary <- extracted$rcom
  boundary_attributes <- sf::st_drop_geometry(rcom_boundary)
  target_key <- unique(rcom_boundary$key)

  has_key <- if ("key" %in% names(x)) {
    !is.na(x$key) & nzchar(x$key)
  } else {
    rep(FALSE, nrow(x))
  }

  result <- list()
  if (any(has_key)) {
    keyed <- x[has_key & x$key %in% target_key, , drop = FALSE]
    if ("rcom_year" %in% intersect(names(keyed), names(boundary_attributes))) {
      polygon_years <- unique(stats::na.omit(keyed$rcom_year))
      boundary_years <- unique(stats::na.omit(boundary_attributes$rcom_year))
      if (length(boundary_years) == 1L && any(!polygon_years %in% boundary_years)) {
        warning(
          "Agricultural community reference years differ. Fude Polygon data: ",
          paste(sort(polygon_years), collapse = ", "), ". Boundaries: ", boundary_years,
          ". Joining by `key`. Matching keys may refer to different communities.",
          call. = FALSE
        )
      }

      boundary_attributes <- dplyr::select(boundary_attributes, -dplyr::all_of("rcom_year"))
    }

    result$fude <- keyed |>
      dplyr::left_join(boundary_attributes, by = "key") |>
      add_fude_centroid()
  }

  if (any(!has_key)) {
    target_lg <- modulus11(target_key)
    legacy <- x[!has_key & x$local_government_cd %in% target_lg, , drop = FALSE]

    if (is.null(year) && length(unique(legacy$issue_year)) > 1L) {
      stop("Specify `year` because polygons without community keys match multiple issue years.", call. = FALSE)
    }

    if (nrow(legacy) > 0L) {
      legacy_result <- intersect_legacy_fude(legacy, rcom_boundary)
      result$fude <- dplyr::bind_rows(result$fude, legacy_result$fude)
      result$fude_split <- legacy_result$fude_split
    }
  }

  if (is.null(result$fude)) {
    stop("No Fude polygons found for the target municipality.", call. = FALSE)
  }
  if (any(has_key) && nrow(result$fude) == 0L) {
    stop("No Fude Polygon keys match the selected boundaries.", call. = FALSE)
  }

  c(result, extracted)
}

intersect_legacy_fude <- function(
  data,
  boundary
) {
  intersection <- sf::st_intersection(sf::st_geometry(data), sf::st_geometry(boundary))
  pairs <- attr(intersection, "idx")
  polygon_rows <- sort(unique(pairs[, 1L]))
  first_match <- match(polygon_rows, pairs[, 1L])

  # The assigned keys and reference years come from the intersected boundaries.
  boundary_attributes <- sf::st_drop_geometry(boundary)
  replace_columns <- intersect(c("key", "rcom_year"), names(boundary_attributes))
  data <- dplyr::select(data, -dplyr::any_of(replace_columns))
  boundary_attributes <- boundary_attributes[, setdiff(names(boundary_attributes), names(data)), drop = FALSE]

  original <- dplyr::bind_cols(
    data[polygon_rows, , drop = FALSE],
    boundary_attributes[pairs[first_match, 2L], , drop = FALSE]
  ) |>
    add_fude_centroid()

  clipped <- dplyr::bind_cols(
    data[pairs[, 1L], , drop = FALSE],
    boundary_attributes[pairs[, 2L], , drop = FALSE]
  ) |>
    sf::st_set_geometry(intersection) |>
    add_fude_centroid(recalculate = TRUE)

  list(fude = original, fude_split = clipped)
}

add_fude_centroid <- function(
  data,
  recalculate = FALSE
) {
  from_attributes <- rep(FALSE, nrow(data))
  if (!recalculate && all(c("point_lng", "point_lat") %in% names(data))) {
    from_attributes <- is.finite(data$point_lng) & is.finite(data$point_lat)
  }

  points <- vector("list", nrow(data))
  points[from_attributes] <- Map(
    \(lng, lat) sf::st_point(c(lng, lat)),
    data[["point_lng"]][from_attributes],
    data[["point_lat"]][from_attributes]
  )
  points[!from_attributes] <- sf::st_centroid(sf::st_geometry(data)[!from_attributes])
  data$centroid <- sf::st_sfc(points, crs = sf::st_crs(data))

  if (recalculate) {
    coords <- sf::st_coordinates(data$centroid)
    data$point_lng <- coords[, 1L]
    data$point_lat <- coords[, 2L]
  }

  data
}
