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
#'   Agricultural community boundary data returned by [read_boundary()].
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
#' @param issue_year
#'   A single numeric Fude Polygon release year or `NULL`. If supplied, filter
#'   `data` to that release year before joining. Supply `issue_year` when polygons
#'   without community keys match the target municipality in multiple release years.
#'
#' @details
#' Polygons with agricultural community keys are matched to the selected
#' boundaries by `key`. If the matched polygons and boundaries have different
#' known reference years, the function warns and returns the matches. The same
#' key can refer to different communities across reference years.
#' For key matches, `fude$rcom_reference_year` records the parcel key's reference
#' year. Joined region names and `rcom$rcom_reference_year` come from the boundaries.
#' An error is raised if the input has keyed polygons, but none of the polygons
#' match the selected boundaries.
#' Selected boundary parts with the same `key` are dissolved before matching.
#' Conflicting non-missing attributes for the same key cause an error.
#'
#' For polygons without community keys, `fude_split` contains the intersections
#' with positive area. The `area` and `a` columns, when present, are recalculated
#' for these pieces. Each original parcel in `fude` is assigned to the selected
#' community with the largest overlap. Ties are broken by the smallest `key`.
#'
#' The `centroid` geometry uses the same CRS as the parcel geometry. Existing
#' `point_lng` and `point_lat` values are interpreted as WGS 84 longitude and
#' latitude in degrees. For split parcels, the recalculated `point_lng` and
#' `point_lat` are also returned in degrees.
#'
#' @returns
#'   A named list of [sf::sf()] objects. The `city` and `kcity` layers contain
#'   a `flag` factor with value `1` for selected regions and `0` for context regions.
#'
#' @seealso [read_fude()], [read_boundary()]
#'
#' @examplesIf interactive()
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path)
#' b <- read_boundary(d)
#' db <- combine_fude(d, b, "\u677e\u5c71\u5e02", "\u57ce\u6771", issue_year = 2022)
#'
#' @export
combine_fude <- function(
  data,
  boundary,
  city,
  kcity = "",
  rcom = "",
  issue_year = NULL
) {
  validate_fude(data)

  if (!is.null(issue_year) &&
      (!is.numeric(issue_year) || length(issue_year) != 1L || !is.finite(issue_year))) {
    stop("`issue_year` must be a single issue year or NULL.", call. = FALSE)
  }

  x <- fude_by_issue_year(data, issue_year)
  if (nrow(x) == 0L) {
    msg <- if (is.null(issue_year)) {
      "No Fude polygons found."
    } else {
      paste("No Fude polygons found for issue year", issue_year)
    }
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
  rcom_boundary <- collapse_boundary_parts(extracted$rcom)
  extracted$rcom <- rcom_boundary
  boundary_attributes <- sf::st_drop_geometry(rcom_boundary)
  target_key <- boundary_attributes$key
  assert_unique_fude_keys(target_key, "the selected boundaries")

  has_key <- if ("key" %in% names(x)) {
    !is.na(x$key) & nzchar(x$key)
  } else {
    rep(FALSE, nrow(x))
  }

  result <- list()
  if (any(has_key)) {
    keyed <- x[has_key & x$key %in% target_key, , drop = FALSE]
    keyed$rcom_reference_year <- fill_missing_fude_year(keyed[["rcom_reference_year"]], NA_integer_, nrow(keyed))
    polygon_years <- unique(stats::na.omit(keyed$rcom_reference_year))
    boundary_years <- unique(stats::na.omit(boundary_attributes[["rcom_reference_year"]]))
    if (length(boundary_years) == 1L && any(!polygon_years %in% boundary_years)) {
      warning(
        "Agricultural community reference years differ. Fude Polygon data: ",
        paste(sort(polygon_years), collapse = ", "), ". Boundaries: ", boundary_years,
        ". Joining by `key`. Matching keys may refer to different communities.",
        call. = FALSE
      )
    }

    result$fude <- keyed |>
      dplyr::left_join(
        dplyr::select(boundary_attributes, -dplyr::any_of("rcom_reference_year")),
        by = "key"
      ) |>
      add_fude_centroid()
  }

  if (any(!has_key)) {
    target_lg <- modulus11(target_key)
    legacy <- x[!has_key & x$local_government_cd %in% target_lg, , drop = FALSE]

    if (is.null(issue_year) && length(unique(legacy$issue_year)) > 1L) {
      stop("Specify `issue_year` because polygons without community keys match multiple issue years.", call. = FALSE)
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

collapse_boundary_parts <- function(
  boundary
) {
  repeated <- duplicated(boundary$key) | duplicated(boundary$key, fromLast = TRUE)
  if (!any(repeated)) {
    return(boundary)
  }

  geometry_column <- attr(boundary, "sf_column")
  dissolved <- boundary[repeated, , drop = FALSE] |>
    dplyr::select(-dplyr::any_of(c("x", "y"))) |>
    dplyr::group_by(.data$key) |>
    dplyr::summarise(
      dplyr::across(-dplyr::any_of(geometry_column), resolve_boundary_attribute),
      .groups = "drop"
    ) |>
    add_xy()

  dplyr::bind_rows(boundary[!repeated, , drop = FALSE], dissolved) |>
    dplyr::arrange(.data$key)
}

intersect_legacy_fude <- function(
  data,
  boundary
) {
  intersection <- sf::st_intersection(sf::st_geometry(data), sf::st_geometry(boundary))
  pairs <- attr(intersection, "idx")

  areal <- which(sf::st_dimension(intersection) == 2L)
  intersection <- intersection[areal]
  pairs <- pairs[areal, , drop = FALSE]
  collections <- which(sf::st_geometry_type(intersection) == "GEOMETRYCOLLECTION")
  if (length(collections)) {
    intersection[collections] <- lapply(collections, function(i) {
      polygons <- sf::st_collection_extract(intersection[i], "POLYGON")
      sf::st_union(polygons)[[1L]]
    })
  }

  areas <- fude_polygon_area(intersection)
  positive <- is.finite(areas) & as.numeric(areas) > 0
  intersection <- intersection[positive]
  pairs <- pairs[positive, , drop = FALSE]
  areas <- areas[positive]

  ranked <- order(
    pairs[, 1L], -as.numeric(areas), boundary$key[pairs[, 2L]], method = "radix"
  )
  primary_match <- ranked[!duplicated(pairs[ranked, 1L])]
  polygon_rows <- pairs[primary_match, 1L]

  # The assigned keys and reference years come from the intersected boundaries.
  boundary_attributes <- sf::st_drop_geometry(boundary)
  replace_columns <- intersect(c("key", "rcom_reference_year"), names(boundary_attributes))
  data <- dplyr::select(data, -dplyr::any_of(replace_columns))
  boundary_attributes <- boundary_attributes[, setdiff(names(boundary_attributes), names(data)), drop = FALSE]

  original <- dplyr::bind_cols(
    data[polygon_rows, , drop = FALSE],
    boundary_attributes[pairs[primary_match, 2L], , drop = FALSE]
  ) |>
    add_fude_centroid()

  clipped <- dplyr::bind_cols(
    data[pairs[, 1L], , drop = FALSE],
    boundary_attributes[pairs[, 2L], , drop = FALSE]
  ) |>
    sf::st_set_geometry(intersection) |>
    add_fude_centroid(recalculate = TRUE)

  if ("area" %in% names(data)) {
    clipped$area <- if (inherits(data$area, "units")) {
      units::set_units(areas, units::deparse_unit(data$area), mode = "standard")
    } else {
      as.numeric(areas)
    }
  }
  if ("a" %in% names(data)) {
    clipped$a <- as.numeric(units::set_units(areas, "a"))
  }

  list(fude = original, fude_split = clipped)
}

add_fude_centroid <- function(
  data,
  recalculate = FALSE
) {
  parcel_crs <- sf::st_crs(data)
  lonlat_crs <- "OGC:CRS84"
  from_attributes <- rep(FALSE, nrow(data))
  if (!recalculate && all(c("point_lng", "point_lat") %in% names(data))) {
    from_attributes <- is.finite(data$point_lng) & is.finite(data$point_lat)
  }

  points <- vector("list", nrow(data))
  if (any(from_attributes)) {
    lonlat_points <- Map(
      \(lng, lat) sf::st_point(c(lng, lat)),
      data[["point_lng"]][from_attributes],
      data[["point_lat"]][from_attributes]
    ) |>
      sf::st_sfc(crs = lonlat_crs)
    points[from_attributes] <- transform_fude_crs(lonlat_points, parcel_crs)
  }
  if (any(!from_attributes)) {
    points[!from_attributes] <- sf::st_centroid(sf::st_geometry(data)[!from_attributes])
  }
  data$centroid <- sf::st_sfc(points, crs = parcel_crs)

  if (recalculate) {
    lonlat_points <- transform_fude_crs(data$centroid, lonlat_crs)
    coords <- sf::st_coordinates(lonlat_points)
    data$point_lng <- coords[, 1L]
    data$point_lat <- coords[, 2L]
  }

  data
}
