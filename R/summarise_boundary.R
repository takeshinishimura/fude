#' Summarise agricultural community boundaries by region
#'
#' @description
#' `summarise_boundary()` summarises prefectures, municipalities, former
#' municipalities, and agricultural communities in a table or text tree.
#'
#' @param boundary A data frame or a list of data frames with boundary attributes,
#'   such as the result of [read_boundary()] or a data frame from
#'   [extract_boundary()]. For prefecture-only data, a `pref_name`, `pref_kana`,
#'   or `pref_romaji` column is sufficient. For lower levels, include `key`
#'   and the corresponding region name columns.
#' @param file For tree output, a file path for UTF-8 text. If `NULL`, print
#'   to the console. An existing file at the specified path is overwritten.
#' @param level Choose `"rcom"` for agricultural communities, `"kcity"` for
#'   former municipalities, `"city"` for municipalities, or `"pref"` for
#'   prefectures. The table returns rows at the selected level. The tree shows
#'   the hierarchy through that level. If `NULL` (the default), include all
#'   available levels in both formats.
#' @param name_style Name styles to display. Use `"all"` (the default), or one
#'   or more of `"kanji"`, `"kana"`, and `"romaji"`. Former municipality names
#'   use `kcity_name` for every style. The table always includes kanji names
#'   when available.
#' @param format Choose `"tree"` (the default) or `"table"`.
#' @param show_year In the tree, show the agricultural community reference
#'   year (`rcom_reference_year`) and boundary dataset year (`boundary_year`) in
#'   the heading. List all known dataset years when more than one is present. Use
#'   `unknown` when a year is unavailable.
#' @param show_key In the tree, show available region codes after names.
#' @param show_count In the tree, append `/ ...` to region labels to show the
#'   number of distinct regions at the next available level. Zero counts are
#'   omitted. Counts include regions immediately below the displayed hierarchy.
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
#' @returns
#' With `format = "table"`, a tibble with one row per region, agricultural
#' community reference year (`rcom_reference_year`), and boundary dataset year
#' (`boundary_year`). The first two columns are `level`, the regional level,
#' and `key`, the regional code. `name` contains the kanji name. The `kana` and
#' `romaji` columns contain the requested additional names. `count` counts
#' distinct regions at the next available level in the input. Missing names,
#' codes, and years are reported as `NA`.
#' Both year columns are character vectors.
#'
#' With `format = "tree"`, invisibly returns a character vector containing one
#' element per line of the full tree.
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
#' summarise_boundary(b, format = "table")
#' summarise_boundary(b, format = "table", level = "city")
#' summarise_boundary(b, format = "tree", name_style = "kanji", max_lines = 4)
#' summarise_boundary(b["pref_name"], format = "tree", show_year = FALSE)
#' summarise_boundary(b, format = "tree", file = tempfile(fileext = ".txt"))
#'
#' @seealso [read_boundary()], [extract_boundary()], [summarise_fude()]
#' @export
summarise_boundary <- function(
  boundary,
  file = NULL,
  level = NULL,
  name_style = "all",
  format = c("tree", "table"),
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
) {
  format <- match.arg(format)
  if (format == "tree") {
    validate_region_tree_output(file, max_lines)
  }

  regions <- c("pref", "city", "kcity", "rcom")
  level_index <- if (!is.null(level)) match(match.arg(level, rev(regions)), regions)
  name_columns <- region_name_columns(regions, name_style)
  all_name_columns <- region_name_columns(regions, "all")
  if (format == "table") {
    kanji_columns <- region_name_columns(regions, "kanji")
    name_columns <- Map(\(kanji, selected) unique(c(kanji, selected)), kanji_columns, name_columns)
  }

  layers <- if (is.data.frame(boundary)) list(boundary) else boundary
  if (!is.list(layers) || !all(vapply(layers, is.data.frame, logical(1)))) {
    stop("`boundary` must be a data frame or a list of data frames.", call. = FALSE)
  }

  layers <- Filter(\(layer) nrow(layer) > 0L, layers)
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
  for (column in year_cols) {
    x[[column]] <- dplyr::na_if(rep_len(as.character(x[[column]]), nrow(x)), "")
  }

  pref_cols <- intersect(name_columns$pref, names(x))
  pref_names <- dplyr::coalesce(!!!x[pref_cols], rep(NA_character_, nrow(x)))
  keys <- x[["key"]]
  rows_with_labels <- which(!is.na(keys) | !is.na(pref_names))

  available_levels <- which(vapply(all_name_columns, \(columns) any(columns %in% names(x)), logical(1)))
  if (length(rows_with_labels) && !length(available_levels)) {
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

  if (format == "table") {
    return(boundary_summary_table(
      x[rows_with_labels, year_cols], rows_with_labels, regions, available_levels,
      name_columns, group_rows, first_label, level_index
    ))
  }
  next_level <- NA_integer_
  if (!is.null(level_index)) {
    next_level <- available_levels[available_levels > level_index][1L]
    available_levels <- available_levels[available_levels <= level_index]
  }
  if (!length(rows_with_labels) || !length(available_levels)) {
    return(write_region_tree(character(), file, max_lines))
  }

  last_level <- utils::tail(available_levels, 1L)
  label_region <- function(group, level, code, child_count) {
    labels <- vapply(name_columns[[level]], first_label, character(1), rows = group)
    labels <- unique(labels[!is.na(labels)])
    key_label <- if (!startsWith(code, "name:") && (show_key || !length(labels))) paste0("[", code, "]")
    label <- paste(c(labels, key_label), collapse = " ")
    if (show_count) {
      if (level == last_level && !is.na(next_level)) {
        child_count <- length(group_rows(group, next_level))
      }
      if (child_count > 0L) {
        label <- paste0(label, " / ", child_count)
      }
    }
    label
  }

  years <- x[["rcom_reference_year"]]
  years[is.na(years)] <- "unknown"
  year_groups <- split(rows_with_labels, years[rows_with_labels])

  lines <- unlist(lapply(names(year_groups), function(year) {
    rows <- year_groups[[year]]
    title <- "Agricultural community boundaries"
    if (show_year) {
      data_years <- x[["boundary_year"]][rows]
      data_years <- sort(unique(data_years[!is.na(data_years) & nzchar(data_years)]))
      data_year_label <- if (length(data_years)) paste(data_years, collapse = ", ") else "unknown"
      title <- paste0(title, " (boundary_year = ", data_year_label, ", rcom_reference_year = ", year, ")")
    } else if (length(year_groups) > 1L) {
      title <- paste0(title, " (rcom_reference_year = ", year, ")")
    }
    c(title, draw_region_tree(rows, available_levels, group_rows, label_region, ascii))
  }), use.names = FALSE)
  write_region_tree(lines, file, max_lines)
}

boundary_summary_table <- function(
  years, rows, regions, levels, name_columns, group_rows, first_label, level_index
) {
  fields <- intersect(c("name", "kana", "romaji"), sub("^[^_]+_", "", unlist(name_columns)))
  empty <- dplyr::tibble(level = character(), key = character())
  empty[fields] <- lapply(fields, \(field) character())
  empty[names(years)] <- years[FALSE, , drop = FALSE]
  empty$count <- integer()

  if (!is.null(level_index)) {
    if (!level_index %in% levels) {
      return(empty)
    }
    levels <- levels[levels >= level_index]
  }

  collect_levels <- function(groups, levels, year) {
    if (!length(groups)) {
      return(empty)
    }
    level <- levels[[1L]]
    region <- regions[[level]]
    keys <- names(groups)
    keys[startsWith(keys, "name:")] <- NA_character_
    result <- dplyr::tibble(level = region, key = keys)
    columns <- paste0(region, "_", fields)
    result[fields] <- lapply(columns, function(column) {
      if (column %in% name_columns[[level]]) {
        return(vapply(groups, \(group) first_label(column, group), character(1), USE.NAMES = FALSE))
      }
      rep(NA_character_, length(groups))
    })
    result[names(year)] <- year[rep(1L, length(groups)), , drop = FALSE]
    result$count <- integer(length(groups))
    if (length(levels) > 1L) {
      children <- lapply(groups, group_rows, levels[[2L]])
      result$count <- lengths(children, use.names = FALSE)
      if (is.null(level_index) && any(result$count > 0L)) {
        return(dplyr::bind_rows(result, collect_levels(do.call(c, unname(children)), levels[-1L], year)))
      }
    }
    result
  }

  year_groups <- years |>
    dplyr::group_by(.data$rcom_reference_year, .data$boundary_year) |>
    dplyr::group_rows()
  summaries <- lapply(year_groups, function(group) {
    collect_levels(group_rows(rows[group], levels[[1L]]), levels, years[group[1L], , drop = FALSE])
  })
  dplyr::bind_rows(empty, summaries)
}

region_name_columns <- function(
  regions,
  name_style
) {
  name_style <- match.arg(name_style, c("all", "kanji", "kana", "romaji"), several.ok = TRUE)
  suffixes <- c(kanji = "name", kana = "kana", romaji = "romaji")
  if (!"all" %in% name_style) {
    suffixes <- suffixes[names(suffixes) %in% name_style]
  }
  columns <- lapply(regions, \(region) paste0(region, "_", if (region == "kcity") "name" else suffixes))
  names(columns) <- regions
  columns
}

draw_region_tree <- function(
  rows,
  levels,
  group_rows,
  label_region,
  ascii
) {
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

validate_region_tree_output <- function(
  file,
  max_lines
) {
  if (!is.null(file) &&
      (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file))) {
    stop("`file` must be a single non-empty file path or NULL.", call. = FALSE)
  }
  if (!is.numeric(max_lines) || is.complex(max_lines) || length(max_lines) != 1L ||
      is.na(max_lines) || max_lines < 0 || max_lines != floor(max_lines)) {
    stop("`max_lines` must be a non-negative integer or Inf.", call. = FALSE)
  }
}

write_region_tree <- function(
  lines,
  file,
  max_lines
) {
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
