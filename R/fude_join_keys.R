normalize_fude_keys <- function(
  data,
  source
) {
  if (!"key" %in% names(data)) {
    stop(source, " must contain a `key` column.", call. = FALSE)
  }

  key <- data[["key"]]
  if (is.list(key)) {
    key <- vapply(
      key,
      \(cell) {
        if (length(cell) != 1L || is.na(cell)) {
          return(NA_character_)
        }
        if (is.numeric(cell)) format_numeric_fude_keys(cell) else as.character(cell)
      },
      character(1)
    )
  } else if (is.numeric(key)) {
    key <- format_numeric_fude_keys(key)
  }

  key <- trimws(as.character(key))
  # Some official boundary keys use hyphens after the five-digit municipality code.
  invalid <- which(is.na(key) | !grepl("^[0-9]{5}[0-9-]{5}$", key))
  if (length(invalid)) {
    stop(
      "Expected a ten-character region `key` in ", source, " at row(s) ",
      paste(utils::head(invalid, 5L), collapse = ", "), ".",
      call. = FALSE
    )
  }

  data$key <- key
  data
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
