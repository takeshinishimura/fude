#' Rename Fude Polygon data
#'
#' @description
#' `rename_fude()` renames the elements of a Fude Polygon data object returned
#' by [read_fude()] by replacing local government codes in the element names
#' with corresponding municipality names, making the object easier to read.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()].
#' @param suffix
#'   Logical. If `FALSE`, municipality suffixes are removed from renamed element
#'   names. For example, romaji suffixes such as `"-shi"` and `"-ku"` are removed
#'   when `romaji` is used.
#' @param romaji
#'   Character scalar or `NULL`. If `NULL`, Japanese municipality names are used.
#'   Otherwise, municipality names are converted to romaji. Supported values are:
#'   `"upper"` for upper case, `"title"` for title case, and `"lower"` for lower
#'   case.
#' @param quiet
#'   Logical. If `FALSE`, print the mapping from old names to new names.
#'
#' @returns
#'   A Fude Polygon data object with renamed elements.
#'
#' @seealso [read_fude()]
#'
#' @examples
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path, quiet = FALSE)
#' d2 <- rename_fude(d)
#' d2 <- rename_fude(d, suffix = FALSE)
#' d2 <- rename_fude(d, romaji = "upper")
#'
#' @export
rename_fude <- function(
  data,
  suffix = TRUE,
  romaji = NULL,
  quiet = TRUE
) {
  validate_fude(data)

  old_names <- names(data)

  if (is.null(old_names)) {
    stop("`data` must have names.")
  }

  nen <- sub("^([^_]*_).*$", "\\1", old_names)
  matching_codes <- sub("^[^_]*_", "", old_names)

  new_names <- get_lg_name(matching_codes, romaji)

  if (!suffix) {
    new_names <- remove_romaji_suffix(new_names)
    new_names <- sub("\u5e02(.*)(\u533a$)", "_\\1", new_names)
    new_names <- sub("(\u5e02|\u533a|\u753a|\u6751)$", "", new_names)
  }

  nochange <- is.na(new_names)
  new_names <- paste0(nen, new_names)
  new_names[nochange] <- old_names[nochange]

  names(data) <- new_names

  if (!quiet) {
    message(paste(paste0(old_names, " -> ", new_names), collapse = "\n"))
  }

  return(data)
}
