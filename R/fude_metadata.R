.onLoad <- function(libname, pkgname) {
  utils::globalVariables(c(".data"))
  NULL
}

validate_fude <- function(
  data,
  allow_projects = FALSE
) {
  valid_layer <- function(layer) {
    is.data.frame(layer) &&
      ("polygon_uuid" %in% names(layer) || (allow_projects && is_land_improvement_layer(layer)))
  }
  required <- if (allow_projects) "a `polygon_uuid` or `uuid` column" else "a `polygon_uuid` column"
  if (is.data.frame(data)) {
    if (!valid_layer(data)) {
      stop("The data frame must contain ", required, ".")
    }
    return(invisible(TRUE))
  }

  if (is.list(data)) {
    if (length(data) == 0) {
      stop("The list must not be empty.")
    }

    if (!all(vapply(data, valid_layer, logical(1)))) {
      stop("All data frames in the list must contain ", required, ".")
    }

    return(invisible(TRUE))
  }

  stop("Supply a data frame or a list of data frames.")
}

is_land_improvement_layer <- function(layer) {
  "uuid" %in% names(layer) && !"polygon_uuid" %in% names(layer)
}

land_improvement_project_codes <- c(national = "MC0001", prefectural = "MC0002")

normalize_project_metadata <- function(layer, source_name = NA_character_) {
  years <- fude_archive_years(source_name, "MC[0-9]{4}")
  layer$data_year <- fill_missing_fude_year(layer[["data_year"]], years[["year"]], nrow(layer))
  layer$rcom_year <- fill_missing_fude_year(
    layer[["rcom_year"]], years[["rcom_year"]], nrow(layer)
  )
  layer
}

land_improvement_project_type <- function(layer, source_name) {
  codes <- land_improvement_project_codes
  type <- rep_len(trimws(as.character(layer[["project_type"]])), nrow(layer))
  type[!type %in% names(codes)] <- NA_character_

  fields <- tolower(names(layer))
  national <- which(fields == "n_tiku_code")
  prefectural <- which(fields == "p_tiku_code")
  if (length(national) && length(prefectural)) {
    has_code <- function(columns) {
      Reduce(`|`, lapply(columns, function(column) {
        values <- trimws(as.character(layer[[column]]))
        !is.na(values) & nzchar(values)
      }))
    }
    has_national <- has_code(national)
    has_prefectural <- has_code(prefectural)
    type[is.na(type) & has_national & !has_prefectural] <- "national"
    type[is.na(type) & has_prefectural & !has_national] <- "prefectural"
  } else if (length(national) || length(prefectural)) {
    type[is.na(type)] <- if (length(national)) "national" else "prefectural"
  }

  years <- fude_archive_years(source_name, "MC[0-9]{4}")
  if (!is.na(years[["year"]])) {
    source_code <- substr(toupper(fude_source_stem(source_name)), 1L, 6L)
    type[is.na(type)] <- names(codes)[match(source_code, codes)]
  }
  type
}

fude_source_stem <- function(name) {
  sub("\\.(fgb|geojson|json|zip(\\.001)?)$", "", basename(as.character(name)), ignore.case = TRUE)
}

normalize_fude_layers <- function(
  data,
  archive_name = NULL,
  rcom_year = NULL
) {
  layers <- if (is.data.frame(data)) list(data) else data
  layer_names <- names(layers)
  layer_pattern <- "^([0-9]{4})_([0-9]{6})$"
  archive_years <- fude_archive_years(archive_name, "MB0001")

  for (i in seq_along(layers)) {
    layer <- layers[[i]]
    layer_name <- fude_source_stem(layer_names[i])
    layer_match <- character()
    if (length(layer_name) && !is.na(layer_name)) {
      layer_match <- regmatches(
        layer_name,
        regexec(layer_pattern, layer_name)
      )[[1L]]
    }

    member_years <- fude_archive_years(layer_name, "MB0001")
    issue_years <- c(
      as.integer(layer_match[2L]), member_years[["year"]], archive_years[["year"]]
    )
    reference_years <- c(rcom_year, member_years[["rcom_year"]], archive_years[["rcom_year"]])

    recorded_issue <- layer[["issue_year"]]
    recorded_reference <- layer[["rcom_year"]]
    if (!is.null(archive_name) && !is.na(member_years[["year"]])) {
      warn_fude_year_conflict("issue_year", c(as.character(unique(recorded_issue)), issue_years), layer_name)
      warn_fude_year_conflict("rcom_year", c(as.character(unique(recorded_reference)), reference_years), layer_name)
    }

    layer$issue_year <- fill_missing_fude_year(recorded_issue, issue_years, nrow(layer))
    if (!is.null(archive_name) || any(!is.na(reference_years))) {
      layer$rcom_year <- fill_missing_fude_year(recorded_reference, reference_years, nrow(layer))
    }

    codes <- fude_layer_lg_codes(layer)
    if (length(layer_match)) {
      codes[is.na(codes) | codes == ""] <- layer_match[3L]
    }
    layer$local_government_cd <- codes
    layers[[i]] <- layer
  }

  layers
}

fude_layer_lg_codes <- function(layer) {
  codes <- rep_len(fude_to_lg_code(layer), nrow(layer))
  codes <- trimws(codes, whitespace = "[\\h\\v]")

  missing_code <- which(is.na(codes) | codes == "")
  key_column <- match("key", tolower(names(layer)))
  if (length(missing_code) && !is.na(key_column)) {
    keys <- layer[[key_column]][missing_code]
    keys <- if (is.numeric(keys)) format_numeric_fude_keys(keys) else trimws(as.character(keys))
    valid <- is_fude_key(keys)
    if (any(valid)) {
      municipality_codes <- substr(keys[valid], 1L, 5L)
      unique_codes <- unique(municipality_codes)
      codes[missing_code[valid]] <- modulus11(unique_codes)[match(municipality_codes, unique_codes)]
    }
  }
  codes
}

fude_archive_years <- function(
  name,
  prefix
) {
  if (!length(name) || is.na(name)) {
    return(c(year = NA_integer_, rcom_year = NA_integer_))
  }
  pattern <- paste0("^", prefix, "_([0-9]{4})_([0-9]{4})_[0-9]{2}$")
  stem <- fude_source_stem(name)
  parts <- regmatches(stem, regexec(pattern, stem, ignore.case = TRUE))[[1L]]
  c(year = as.integer(parts[2L]), rcom_year = as.integer(parts[3L]))
}

fill_missing_fude_year <- function(recorded, candidates, n) {
  fallback <- candidates[!is.na(candidates)][1L]
  if (is.null(recorded)) {
    return(rep(fallback, n))
  }
  if (!is.integer(recorded) || is.factor(recorded)) {
    recorded <- as.integer(as.character(recorded))
  }
  recorded[is.na(recorded)] <- fallback
  recorded
}

warn_fude_year_conflict <- function(
  column,
  values,
  layer_name
) {
  values <- trimws(values)
  known <- unique(values[!is.na(values) & nzchar(values)])
  if (length(known) > 1L) {
    warning(
      "Conflicting `", column, "` values for layer ", layer_name,
      " (", paste(known, collapse = ", "), "). Using recorded values where available.",
      call. = FALSE
    )
  }
}

fude_by_issue_year <- function(
  data,
  issue_year
) {
  bind_fude_by_year(normalize_fude_layers(data), "issue_year", issue_year)
}

bind_fude_by_year <- function(layers, year_column, years) {
  if (!is.null(years)) {
    layers <- lapply(
      layers,
      \(d) d[!is.na(d[[year_column]]) & d[[year_column]] %in% years, , drop = FALSE]
    )
    matching <- vapply(layers, nrow, integer(1)) > 0L
    layers <- if (any(matching)) layers[matching] else layers[1L]
  }

  dplyr::bind_rows(layers)
}

transform_fude_crs <- function(
  data,
  crs
) {
  if (is.null(crs)) {
    return(data)
  }

  source <- sf::st_crs(data)
  target <- sf::st_crs(crs)
  if (is.na(source) || is.na(target)) {
    stop("Both source and target CRS must be defined.", call. = FALSE)
  }
  if (source != target) {
    data <- sf::st_transform(data, crs = target)
  }

  data
}

fude_polygon_area <- function(
  geometry
) {
  sf::st_area(sf::st_transform(geometry, 6933L))
}
