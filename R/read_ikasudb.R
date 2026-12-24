#' Read a shuraku excel file
#'
#' @description
#' `read_ikasudb()` reads a shuraku Excel or CSV file provided by MAFF and joins its
#' tabular contents to agricultural community boundary data. The input file
#' must contain a unique ten-character `key` for each row. Numeric Excel keys
#' are padded to restore the leading zero where applicable.
#'
#' @param boundary
#'   Agricultural community boundary data, typically returned by [read_boundary()].
#'   This can be a single boundary object or a list of boundary objects.
#' @param path
#'   Path to an `.xlsx` file provided by MAFF or a `.csv` file.
#' @param na
#'   Character vector of strings to interpret as missing values. Defaults to
#'   `c("-", "\u2026")`.
#' @param zero
#'   Logical. If `TRUE`, treat masked values (`"x"` and `"X"`) as zero before
#'   numeric conversion.
#' @param rcom_reference_year
#'   A single four-digit agricultural community reference year for the input
#'   statistics. If `NULL`, use the reference year in a recognised MAFF file name.
#'
#' @details
#' In a file name such as `IA0001_2023_2020_38.xlsx`, the source data year is
#' 2023 and the agricultural community reference year is 2020.
#' An explicit `rcom_reference_year` must agree with the year in a recognised file name.
#' Supply boundaries from a single reference year. If the statistics and
#' boundaries use different known reference years, the function warns and joins
#' by `key`. Matching keys may refer to different communities across reference
#' years. If either year is unknown, the join uses `key` without a year check.
#'
#' @returns
#'   An [sf::sf()] object created by joining the input data to `boundary`.
#'   The `ikasudb_sources` attribute records the file name (without its
#'   directory), source data year, and community reference year for use by
#'   [cite_fude()]. Unknown years are recorded as `NA`.
#'
#' @seealso [read_boundary()], [cite_fude()]
#'
#' @export
read_ikasudb <- function(
  boundary,
  path,
  na = c("-", "\u2026"),
  zero = TRUE,
  rcom_reference_year = NULL
) {
  common_cols <- c(
    "key",
    "pref", "city", "kcity", "rcom",
    "pref_name", "city_name", "kcity_name", "rcom_name"
  )

  new_df <- read_ikasudb_table(path, na) |>
    dplyr::rename_with(tolower, dplyr::any_of(toupper(common_cols))) |>
    dplyr::mutate(
      dplyr::across(
        .cols = dplyr::where(is.character) & !dplyr::any_of(common_cols),
        .fns = \(col) {
          col2 <- trimws(col)

          if (isTRUE(zero)) {
            col2[col2 %in% c("x", "X")] <- "0"
          }

          col_no_na <- col2[!is.na(col2)]

          if (length(col_no_na) > 0 && all(grepl("^\\d+(\\.\\d+)?$", col_no_na))) {
            as.numeric(col2)
          } else {
            col2
          }
        }
      )
    )

  layers <- if (is.data.frame(boundary)) list(boundary) else boundary
  if (!length(layers)) {
    stop("`boundary` must contain a `key` column.", call. = FALSE)
  }
  boundary_df <- dplyr::bind_rows(lapply(layers, normalize_fude_keys, source = "`boundary`"))
  source <- ikasudb_source(path, rcom_reference_year)
  check_ikasudb_reference_year(boundary_df, source$rcom_reference_year)

  assert_unique_fude_keys(new_df$key, "the input file")
  attributes <- dplyr::select(new_df, -dplyr::any_of(setdiff(common_cols, "key")))
  result <- dplyr::left_join(boundary_df, attributes, by = "key", na_matches = "never")
  prior_sources <- lapply(layers, attr, which = "ikasudb_sources", exact = TRUE)
  attr(result, "ikasudb_sources") <- unique(dplyr::bind_rows(prior_sources, source))
  result
}

ikasudb_source <- function(
  path,
  rcom_reference_year
) {
  filename <- basename(path)
  pattern <- "^[A-Z]{2}[0-9]{4}_([0-9]{4})_([1-9][0-9]{3})_[0-9]{2}\\.(xlsx|csv)$"
  parts <- regmatches(filename, regexec(pattern, filename, ignore.case = TRUE))[[1L]]
  data_year <- as.integer(parts[2L])
  if (!is.na(data_year) && data_year < 1000L) {
    data_year <- NA_integer_
  }
  file_reference_year <- as.integer(parts[3L])

  if (is.null(rcom_reference_year)) {
    rcom_reference_year <- file_reference_year
  } else {
    if ((!is.numeric(rcom_reference_year) && !is.character(rcom_reference_year)) ||
        length(rcom_reference_year) != 1L || is.na(rcom_reference_year) ||
        !grepl("^[1-9][0-9]{3}$", rcom_reference_year)) {
      stop("`rcom_reference_year` must be a single four-digit year.", call. = FALSE)
    }

    rcom_reference_year <- as.integer(rcom_reference_year)
    if (!is.na(file_reference_year) && rcom_reference_year != file_reference_year) {
      stop(
        "`rcom_reference_year` (", rcom_reference_year, ") conflicts with the reference year in ",
        filename, " (", file_reference_year, ").",
        call. = FALSE
      )
    }
  }

  data.frame(filename = filename, data_year = data_year, rcom_reference_year = rcom_reference_year)
}

check_ikasudb_reference_year <- function(
  boundary,
  rcom_reference_year
) {
  boundary_years <- unique(as.character(stats::na.omit(boundary[["rcom_reference_year"]])))
  if (length(boundary_years) > 1L) {
    stop(
      "Supply boundaries for a single agricultural community reference year. Found: ",
      paste(sort(boundary_years), collapse = ", "), ".",
      call. = FALSE
    )
  }

  if (length(boundary_years) && !is.na(rcom_reference_year) && rcom_reference_year != boundary_years[[1L]]) {
    warning(
      "Agricultural community reference years differ. Statistics: ", rcom_reference_year,
      ". Boundaries: ", boundary_years[[1L]],
      ". Joining by `key`. Matching keys may refer to different communities.",
      call. = FALSE
    )
  }
}

read_ikasudb_table <- function(
  path,
  na
) {
  path_ext <- tolower(tools::file_ext(path))
  header <- switch(
    path_ext,
    "xlsx" = readxl::read_excel(path, n_max = 0L, .name_repair = "minimal"),
    "csv" = readr::read_csv(path, n_max = 0L, name_repair = "minimal", show_col_types = FALSE),
    stop("`path` must have extension '.xlsx' or '.csv'.", call. = FALSE)
  )

  key <- which(tolower(names(header)) == "key")
  if (length(key) != 1L) {
    stop("The input file must contain exactly one `KEY` column.", call. = FALSE)
  }

  if (path_ext == "xlsx") {
    # Keep Excel cell types so that a missing leading zero can be restored
    # only for a number cell.
    col_types <- rep("guess", ncol(header))
    col_types[key] <- "list"
    data <- readxl::read_excel(path, na = na, col_types = col_types)
  } else {
    col_types <- stats::setNames(list(readr::col_character()), names(header)[key])
    data <- readr::read_csv(
      path,
      na = na,
      col_types = do.call(readr::cols, col_types),
      show_col_types = FALSE
     )
   }

  names(data)[key] <- "key"
  normalize_fude_keys(data, "the input file")
}
