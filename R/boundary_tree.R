#' Format agricultural community boundaries as a text tree
#'
#' @description
#' `boundary_tree()` displays prefectures, municipalities, former municipalities,
#' and agricultural communities as a tree that can be printed or saved as text.
#'
#' @param boundary A data frame or a list of data frames with boundary attributes,
#'   such as the result of [get_boundary()] or a data frame from
#'   [extract_boundary()]. For prefecture-only data, `pref_name` is sufficient.
#'   For lower levels, include `key` and a name column (`city_name`,
#'   `kcity_name`, or `rcom_name`) or, when `show_romaji = TRUE`, a corresponding
#'   `_romaji` column.
#' @param file A file path for UTF-8 text output. If `NULL`, display the tree
#'   in the console. An existing file at the specified path is overwritten.
#' @param show_romaji Logical. If `TRUE`, include Romanized names where available.
#' @param show_year Logical. If `TRUE`, show the agricultural community reference
#'   year (`rcom_reference_year`) and boundary dataset year (`boundary_year`) in the
#'   heading. List all known dataset years when more than one is present. Use
#'   `unknown` when a year is unavailable.
#' @param show_key Logical. If `TRUE`, show available region codes next to names.
#' @param show_count Logical. If `TRUE`, append `/ ...` to region labels with
#'   child nodes. The count includes the distinct nodes displayed immediately
#'   below that label.
#' @param ascii Logical. If `TRUE`, use ASCII branch markers.
#' @param max_lines A non-negative integer or `Inf` (the default). Limits the
#'   number of tree lines displayed in the console, including headings. When
#'   lines are omitted, an additional line reports how many. File output and
#'   the returned character vector contain the full tree.
#'
#' @details
#' Nodes are identified by the first 2, 5, 7, or 10 characters of `key`, so
#' regions with the same name remain distinct. Levels with no label column
#' across the input are skipped. Any available lower levels are
#' attached to the nearest displayed parent. When a name is missing within a
#' displayed level, the region code serves as its label. In prefecture-only
#' data without `key`, missing or blank names are skipped and repeated names
#' appear once per reference year. A name that matches a single prefecture
#' code in the same tree is grouped with that prefecture. Boundaries spanning
#' multiple reference years are shown as separate trees with the reference year
#' in each heading.
#'
#' @returns Invisibly returns a character vector containing one element per line.
#'
#' @examples
#' b <- data.frame(
#'   key = c("3820102001", "3820102002"),
#'   pref_name = "\u611b\u5a9b\u770c",
#'   city_name = "\u677e\u5c71\u5e02",
#'   kcity_name = "\u8208\u5c45\u5cf6\u6751",
#'   rcom_name = c("\u5fa1\u624b\u6d17", "\u6cca"),
#'   rcom_reference_year = 2025L,
#'   boundary_year = 2025L
#' )
#' boundary_tree(b, show_count = TRUE)
#' boundary_tree(b, max_lines = 4)
#' boundary_tree(b["pref_name"], show_year = FALSE)
#' boundary_tree(b, file = tempfile(fileext = ".txt"))
#'
#' @export
boundary_tree <- function(
  boundary,
  file = NULL,
  show_romaji = TRUE,
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
) {
  if (!is.null(file) &&
      (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file))) {
    stop("`file` must be a single non-empty file path or NULL.", call. = FALSE)
  }
  if (!is.numeric(max_lines) || is.complex(max_lines) || length(max_lines) != 1L ||
      is.na(max_lines) || max_lines < 0 || max_lines != floor(max_lines)) {
    stop("`max_lines` must be a non-negative integer or Inf.", call. = FALSE)
  }

  write_tree <- function(lines) {
    if (is.null(file)) {
      preview <- lines
      omitted <- length(lines) - max_lines
      if (omitted > 0L) {
        note <- sprintf(
          ngettext(omitted, "... (%.0f line omitted)", "... (%.0f lines omitted)"),
          omitted
        )
        preview <- c(lines[seq_len(max_lines)], note)
      }
      writeLines(preview)
    } else {
      writeLines(enc2utf8(lines), con = file, useBytes = TRUE)
    }
    invisible(lines)
  }

  layers <- if (is.data.frame(boundary)) list(boundary) else boundary
  if (!is.list(layers) || !all(vapply(layers, is.data.frame, logical(1)))) {
    stop("`boundary` must be a data frame or a list of data frames.", call. = FALSE)
  }

  layers <- Filter(\(layer) nrow(layer) > 0L, layers)
  if (!length(layers)) {
    return(write_tree(character()))
  }

  name_cols <- c("pref_name", "city_name", "kcity_name", "rcom_name")
  romaji_cols <- sub("_name$", "_romaji", name_cols)
  year_cols <- c("rcom_reference_year", "boundary_year")
  tree_cols <- c("key", name_cols, romaji_cols, year_cols)
  lower_label_cols <- c(name_cols[-1L], romaji_cols[-1L])
  x <- dplyr::bind_rows(lapply(layers, function(layer) {
    layer <- sf::st_drop_geometry(layer)
    layer <- layer[, intersect(tree_cols, names(layer)), drop = FALSE]
    present_year_cols <- intersect(year_cols, names(layer))
    layer[present_year_cols] <- lapply(layer[present_year_cols], as.character)
    if ("key" %in% names(layer) || !"pref_name" %in% names(layer) ||
        any(lower_label_cols %in% names(layer))) {
      return(normalize_fude_keys(layer, "`boundary`"))
    }

    layer$pref_name <- trimws(as.character(layer$pref_name))
    layer$key <- rep(NA_character_, nrow(layer))
    layer[!is.na(layer$pref_name) & nzchar(layer$pref_name), , drop = FALSE]
  }))
  if (!nrow(x)) {
    return(write_tree(character()))
  }

  available_levels <- which(
    name_cols %in% names(x) | (show_romaji & romaji_cols %in% names(x))
  )
  if (!length(available_levels)) {
    stop("Missing boundary columns: supply at least one region name column.", call. = FALSE)
  }

  keys <- x$key
  key_widths <- c(2L, 5L, 7L, 10L)
  deepest_level <- ifelse(
    substr(keys, 8L, 10L) != "000", 4L,
    ifelse(substr(keys, 6L, 7L) != "00", 3L, 2L)
  )
  deepest_level[is.na(keys)] <- 1L
  branches <- if (ascii) {
    c(branch = "|- ", last = "`- ", continuation = "|   ")
  } else {
    c(branch = "\u251c\u2500 ", last = "\u2514\u2500 ", continuation = "\u2502   ")
  }

  first_label <- function(column, rows) {
    values <- as.character(x[[column]][rows])
    values <- values[!is.na(values) & nzchar(values)]
    if (length(values)) values[[1L]] else ""
  }

  group_rows <- function(rows, level) {
    rows <- rows[deepest_level[rows] >= level]
    codes <- substr(keys[rows], 1L, key_widths[level])
    keyless <- is.na(codes)
    if (any(keyless)) {
      pref_names <- as.character(x[["pref_name"]][rows])
      codes_by_name <- split(codes[!keyless], pref_names[!keyless])
      codes[keyless] <- vapply(pref_names[keyless], function(pref_name) {
        matching_codes <- unique(codes_by_name[[pref_name]])
        if (length(matching_codes) == 1L) matching_codes else paste0("name:", pref_name)
      }, character(1))
    }
    split(rows, codes)
  }

  draw_tree <- function(
    groups,
    levels, indent = ""
  ) {
    level <- levels[[1L]]
    next_levels <- levels[-1L]
    unlist(lapply(seq_along(groups), function(i) {
      group <- groups[[i]]
      label <- first_label(name_cols[level], group)
      code <- names(groups)[i]
      if (!startsWith(code, "name:") && (show_key || !nzchar(label))) {
        label <- trimws(paste0(label, " [", code, "]"))
      }
      if (show_romaji) {
        romaji <- first_label(romaji_cols[level], group)
        if (nzchar(romaji)) {
          label <- paste0(label, " ", romaji, "")
        }
      }

      last <- i == length(groups)
      marker <- if (last) branches[["last"]] else branches[["branch"]]
      line <- paste0(indent, marker, label)
      if (!length(next_levels)) {
        return(line)
      }

      children <- group_rows(group, next_levels[[1L]])
      if (!length(children)) {
        return(line)
      }
      if (show_count) {
        line <- paste0(line, " / ", length(children))
      }

      next_indent <- paste0(indent, if (last) "    " else branches[["continuation"]])
      c(line, draw_tree(children, next_levels, next_indent))
    }), use.names = FALSE)
  }

  years <- x[["rcom_reference_year"]]
  if (is.null(years)) {
    years <- rep(NA_character_, nrow(x))
  }
  years[is.na(years) | !nzchar(years)] <- "unknown"
  year_groups <- split(seq_len(nrow(x)), years)

  lines <- unlist(lapply(names(year_groups), function(year) {
    rows <- year_groups[[year]]
    title <- "Agricultural community boundaries"
    if (show_year) {
      data_years <- x[["boundary_year"]][rows]
      data_years <- sort(unique(data_years[!is.na(data_years) & nzchar(data_years)]))
      data_year_label <- if (length(data_years)) paste(data_years, collapse = ", ") else "unknown"
      title <- paste0(title, " (rcom_reference_year = ", year, ", boundary_year = ", data_year_label, ")")
    } else if (length(year_groups) > 1L) {
      title <- paste0(title, " (rcom_reference_year = ", year, ")")
    }
    groups <- group_rows(rows, available_levels[[1L]])
    c(title, draw_tree(groups, available_levels))
  }), use.names = FALSE)
  write_tree(lines)
}
