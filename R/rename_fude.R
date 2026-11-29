#' Rename Fude Polygon data
#'
#' @description
#' `rename_fude()` renames the elements of a Fude Polygon data object returned
#' by [read_fude()]. It replaces municipality codes in layer names with
#' municipality names and prefecture codes in `MB0001` layer names with
#' prefecture names.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()].
#' @param suffix
#'   Logical. If `FALSE`, municipality suffixes are removed from renamed element
#'   names. For example, romaji suffixes such as `"-shi"` and `"-ku"` are removed
#'   when `romaji` is used.
#' @param romaji
#'   Character scalar or `NULL`. If `NULL`, Japanese region names are used.
#'   Otherwise, region names are given in romaji. Supported values are
#'   `"upper"` for upper case, `"title"` for title case, and `"lower"` for lower
#'   case.
#' @param quiet
#'   Logical. If `FALSE`, print the mapping from old names to new names.
#'
#' @details
#' Any year prefix in the original layer name is retained. Layer names without
#' a recognized code or a name in the requested language are kept as supplied.
#' If a new name would be duplicated, the region code is added to distinguish
#' the renamed layers.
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
  old_names <- names(data)
  if (!is.list(data) || is.data.frame(data) || is.null(old_names)) {
    stop("`data` must be a named list of Fude Polygon layers.", call. = FALSE)
  }
  validate_fude(data)

  if (!is.null(romaji) && (!is.character(romaji) || length(romaji) != 1L ||
      !romaji %in% c("upper", "title", "lower"))) {
    stop("`romaji` must be NULL, \"upper\", \"title\", or \"lower\".", call. = FALSE)
  }

  municipality <- grepl("^([^_]*_)?[0-9]{6}$", old_names)
  prefecture <- grepl("^MB0001_[0-9]{4}_[0-9]{4}_[0-9]{2}$", old_names, ignore.case = TRUE)
  codes <- sub("^.*_", "", old_names)
  labels <- rep(NA_character_, length(old_names))

  municipality_names <- get_lg_name(codes[municipality], romaji)
  if (!suffix) {
    municipality_names <- remove_romaji_suffix(municipality_names)
    municipality_names <- sub("\u5e02(.*)(\u533a$)", "_\\1", municipality_names)
    municipality_names <- sub("(\u5e02|\u533a|\u753a|\u6751)$", "", municipality_names)
  }
  labels[municipality] <- municipality_names

  pref_table <- fude::pref_code_table
  pref_index <- match(codes[prefecture], pref_table$pref)
  labels[prefecture] <- if (is.null(romaji)) {
    pref_table$pref_name[pref_index]
  } else {
    pref_names <- pref_table$pref_romaji[pref_index]
    switch(romaji, upper = toupper(pref_names), title = pref_names, lower = tolower(pref_names))
  }

  renamed <- !is.na(labels) & nzchar(labels)
  new_names <- old_names
  prefixes <- sub("[0-9]+$", "", old_names[renamed])
  new_names[renamed] <- paste0(prefixes, labels[renamed])

  collisions <- renamed & (duplicated(new_names) | duplicated(new_names, fromLast = TRUE))
  if (any(collisions)) {
    new_names[collisions] <- paste0(new_names[collisions], " [", codes[collisions], "]")
    existing_names <- unique(old_names[!renamed])
    unique_names <- make.unique(c(existing_names, new_names[renamed]), sep = "_")
    new_names[renamed] <- unique_names[length(existing_names) + seq_len(sum(renamed))]
  }

  names(data) <- new_names

  if (!quiet) {
    message(paste(paste0(old_names, " -> ", new_names), collapse = "\n"))
  }

  return(data)
}
