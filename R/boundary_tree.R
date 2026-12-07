#' Format agricultural community boundaries as a text tree
#'
#' @description
#' `boundary_tree()` displays prefectures, municipalities, former municipalities,
#' and agricultural communities as a tree that can be printed or saved as text.
#'
#' @param boundary A data frame or a list of data frames with boundary attributes,
#'   such as the result of [get_boundary()] or a data frame from
#'   [extract_boundary()]. For prefecture-only data, a `pref_name`, `pref_kana`,
#'   or `pref_romaji` column is sufficient. For lower levels, include `key`
#'   and the corresponding region name columns.
#' @param file A file path for UTF-8 text output. If `NULL`, display the tree
#'   in the console. An existing file at the specified path is overwritten.
#' @param name_style Name styles to display. Use `"all"` (the default), or one
#'   or more of `"kanji"`, `"kana"`, and `"romaji"`. Former municipality names
#'   use `kcity_name` for every style.
#' @param show_year Logical. If `TRUE`, show the agricultural community reference
#'   year (`rcom_reference_year`) and boundary dataset year (`boundary_year`) in
#'   the heading. List all known dataset years when more than one is present. Use
#'   `unknown` when a year is unavailable.
#' @param show_key Logical. If `TRUE`, show available region codes after names.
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
#' attached to the nearest displayed parent. When none of the selected names
#' are available for a region, its code serves as its label. In prefecture-only
#' data without `key`, rows without a selected name are skipped and repeated
#' names appear once per reference year. A name that matches a single prefecture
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
#'   rcom_romaji = c("Mitarai", "Tomari"),
#'   rcom_reference_year = 2025L,
#'   boundary_year = 2025L
#' )
#' boundary_tree(b, show_count = TRUE)
#' boundary_tree(b, name_style = "kanji")
#' boundary_tree(b, max_lines = 4)
#' boundary_tree(b["pref_name"], show_year = FALSE)
#' boundary_tree(b, file = tempfile(fileext = ".txt"))
#'
#' @export
boundary_tree <- function(
  boundary,
  file = NULL,
  name_style = "all",
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
) {
  validate_region_tree_output(file, max_lines)

  regions <- c("pref", "city", "kcity", "rcom")
  name_columns <- region_name_columns(regions, name_style)
  all_name_columns <- region_name_columns(regions, "all")

  layers <- if (is.data.frame(boundary)) list(boundary) else boundary
  if (!is.list(layers) || !all(vapply(layers, is.data.frame, logical(1)))) {
    stop("`boundary` must be a data frame or a list of data frames.", call. = FALSE)
  }

  layers <- Filter(\(layer) nrow(layer) > 0L, layers)
  if (!length(layers)) {
    return(write_region_tree(character(), file, max_lines))
  }

  year_cols <- c("rcom_reference_year", "boundary_year")
  label_cols <- unlist(all_name_columns, use.names = FALSE)
  tree_cols <- c("key", label_cols, year_cols)
  lower_label_cols <- setdiff(label_cols, all_name_columns$pref)
  x <- dplyr::bind_rows(lapply(layers, function(layer) {
    layer <- sf::st_drop_geometry(layer)
    layer <- layer[, intersect(tree_cols, names(layer)), drop = FALSE]
    present_label_cols <- intersect(label_cols, names(layer))
    layer[present_label_cols] <- lapply(layer[present_label_cols], \(column) {
      dplyr::na_if(trimws(as.character(column), whitespace = "[\\h\\v]"), "")
    })
    present_year_cols <- intersect(year_cols, names(layer))
    layer[present_year_cols] <- lapply(layer[present_year_cols], as.character)
    if ("key" %in% names(layer) || !any(all_name_columns$pref %in% names(layer)) ||
        any(lower_label_cols %in% names(layer))) {
      return(normalize_fude_keys(layer, "`boundary`"))
    }

    layer$key <- rep(NA_character_, nrow(layer))
    layer
  }))

  pref_cols <- intersect(name_columns$pref, names(x))
  pref_names <- dplyr::coalesce(!!!x[pref_cols], rep(NA_character_, nrow(x)))
  keys <- x$key
  rows_with_labels <- which(!is.na(keys) | !is.na(pref_names))
  if (!length(rows_with_labels)) {
    return(write_region_tree(character(), file, max_lines))
  }

  available_levels <- which(vapply(all_name_columns, \(columns) any(columns %in% names(x)), logical(1)))
  if (!length(available_levels)) {
    stop("Missing boundary columns: supply at least one region name column.", call. = FALSE)
  }

  key_widths <- c(2L, 5L, 7L, 10L)
  deepest_level <- ifelse(
    substr(keys, 8L, 10L) != "000", 4L,
    ifelse(substr(keys, 6L, 7L) != "00", 3L, 2L)
  )
  deepest_level[is.na(keys)] <- 1L
  first_label <- function(column, rows) {
    values <- as.character(x[[column]][rows])
    values[!is.na(values)][1L]
  }

  group_rows <- function(rows, level) {
    rows <- rows[deepest_level[rows] >= level]
    codes <- substr(keys[rows], 1L, key_widths[level])
    keyless <- is.na(codes)
    if (any(keyless)) {
      matching_names <- unlist(x[rows[!keyless], pref_cols, drop = FALSE], use.names = FALSE)
      codes_by_name <- split(rep(codes[!keyless], length(pref_cols)), matching_names)
      codes[keyless] <- vapply(pref_names[rows[keyless]], function(pref_name) {
        matching_codes <- unique(codes_by_name[[pref_name]])
        if (length(matching_codes) == 1L) matching_codes else paste0("name:", pref_name)
      }, character(1))
    }
    split(rows, codes)
  }

  label_region <- function(group, level, code, n_children) {
    labels <- vapply(name_columns[[level]], first_label, character(1), rows = group)
    labels <- unique(labels[!is.na(labels)])
    key_label <- if (!startsWith(code, "name:") && (show_key || !length(labels))) paste0("[", code, "]")
    label <- paste(c(labels, key_label), collapse = " ")
    if (show_count && n_children > 0L) {
      label <- paste0(label, " / ", n_children)
    }
    label
  }

  years <- x[["rcom_reference_year"]]
  if (is.null(years)) {
    years <- rep(NA_character_, nrow(x))
  }
  years[is.na(years) | !nzchar(years)] <- "unknown"
  year_groups <- split(rows_with_labels, years[rows_with_labels])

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
    c(title, draw_region_tree(rows, available_levels, group_rows, label_region, ascii))
  }), use.names = FALSE)
  write_region_tree(lines, file, max_lines)
}

region_name_columns <- function(regions, name_style) {
  name_style <- match.arg(name_style, c("all", "kanji", "kana", "romaji"), several.ok = TRUE)
  suffixes <- c(kanji = "name", kana = "kana", romaji = "romaji")
  if (!"all" %in% name_style) {
    suffixes <- suffixes[names(suffixes) %in% name_style]
  }
  columns <- lapply(regions, \(region) paste0(region, "_", if (region == "kcity") "name" else suffixes))
  names(columns) <- regions
  columns
}

draw_region_tree <- function(rows, levels, group_rows, label_region, ascii) {
  branches <- if (ascii) {
    c(branch = "|- ", last = "`- ", continuation = "|   ")
  } else {
    c(branch = "\u251c\u2500 ", last = "\u2514\u2500 ", continuation = "\u2502   ")
  }

  draw <- function(groups, levels, indent = "") {
    level <- levels[[1L]]
    next_levels <- levels[-1L]
    unlist(lapply(seq_along(groups), function(i) {
      group <- groups[[i]]
      children <- if (length(next_levels)) group_rows(group, next_levels[[1L]]) else list()
      label <- label_region(group, level, names(groups)[[i]], length(children))
      last <- i == length(groups)
      marker <- if (last) branches[["last"]] else branches[["branch"]]
      line <- paste0(indent, marker, label)
      if (!length(children)) {
        return(line)
      }
      next_indent <- paste0(indent, if (last) "    " else branches[["continuation"]])
      c(line, draw(children, next_levels, next_indent))
    }), use.names = FALSE)
  }

  draw(group_rows(rows, levels[[1L]]), levels)
}

validate_region_tree_output <- function(file, max_lines) {
  if (!is.null(file) &&
      (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file))) {
    stop("`file` must be a single non-empty file path or NULL.", call. = FALSE)
  }
  if (!is.numeric(max_lines) || is.complex(max_lines) || length(max_lines) != 1L ||
      is.na(max_lines) || max_lines < 0 || max_lines != floor(max_lines)) {
    stop("`max_lines` must be a non-negative integer or Inf.", call. = FALSE)
  }
}

write_region_tree <- function(lines, file, max_lines) {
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
