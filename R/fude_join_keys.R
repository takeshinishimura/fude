standardize_fude_key_column <- function(layer) {
  key_col <- which(tolower(names(layer)) == "key")
  if (length(key_col) > 1L) {
    stop("Each layer in `data` can contain only one `key` column (case-insensitive).", call. = FALSE)
  }
  names(layer)[key_col] <- "key"
  layer
}

normalize_fude_keys <- function(
  data,
  source,
  allow_missing = FALSE
) {
  if (!"key" %in% names(data)) {
    stop(source, " must contain a `key` column.", call. = FALSE)
  }

  format_key <- function(values) {
    formatted <- if (is.numeric(values)) {
      format_numeric_fude_keys(values)
    } else {
      trimws(as.character(values), whitespace = "[\\h\\v]")
    }
    # Keep missing input distinct from an invalid numeric key until validation.
    formatted[is.na(values)] <- ""
    formatted
  }

  key <- data[["key"]]
  if (is.list(key)) {
    key <- vapply(key, \(cell) {
      if (length(cell) != 1L) {
        return(NA_character_)
      }
      format_key(cell)
    }, character(1))
  } else {
    key <- format_key(key)
  }

  blank <- !is.na(key) & key == ""
  invalid <- which(!is_fude_key(key) & !(allow_missing & blank))
  if (length(invalid)) {
    stop(
      "Expected a ten-character region `key` in ", source, " at row(s) ",
      paste(utils::head(invalid, 5L), collapse = ", "), ".",
      call. = FALSE
    )
  }

  key[blank] <- NA_character_
  data$key <- key
  data
}

is_fude_key <- function(key) {
  # Some official boundary keys use hyphens after the five-digit municipality code.
  grepl("^[0-9]{5}[0-9-]{5}$", key)
}

format_numeric_fude_keys <- function(
  key
) {
  # A numeric cell can lose one zero when the prefecture code is 01 through 09.
  valid <- is.finite(key) & key == trunc(key) & key >= 1e8 & key <= 9999999999
  formatted <- rep(NA_character_, length(key))
  formatted[valid] <- sprintf("%010.0f", key[valid])
  formatted
}

assert_unique_fude_keys <- function(
  key,
  source
) {
  duplicates <- unique(key[duplicated(key)])
  if (length(duplicates)) {
    stop(
      "Duplicate `key` in ", source, ": ",
      paste(utils::head(duplicates, 5L), collapse = ", "), ".",
      call. = FALSE
    )
  }
  invisible(NULL)
}

resolve_boundary_attribute <- function(
  col
) {
  values <- unique(col[!is.na(col)])
  if (length(values) > 1L) {
    stop(
      "Conflicting values in `", dplyr::cur_column(), "` for key ",
      dplyr::cur_group()[["key"]], ".",
      call. = FALSE
    )
  }
  dplyr::first(values)
}
