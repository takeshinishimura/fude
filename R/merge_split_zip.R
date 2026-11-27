#' Merge Split ZIP Files of MAFF Fude Polygon Data
#'
#' @description
#' `merge_split_zip()` combines split ZIP files of Fude Polygon data
#' provided by MAFF into a single ZIP archive.
#'
#' @details
#' All parts of the split ZIP archive (e.g., `.zip.001`, `.zip.002`,
#' and `.zip.003`) must be downloaded to the same directory before
#' running this function.
#'
#' The files are concatenated in numerical order to reconstruct
#' the original ZIP archive. Its file listing is checked before it is saved.
#' The resulting ZIP file is not extracted. The original split files are
#' preserved.
#'
#' @param path
#'   Path to the first part (`.zip.001`) of a split ZIP archive.
#' @param output_dir
#'   Directory in which to save the merged ZIP file.
#'   Defaults to the same directory as `path`.
#' @param quiet
#'   Logical. If `TRUE`, suppress progress messages.
#' @param overwrite
#'   Whether to replace an existing ZIP file. If `NULL` (the default), ask for
#'   confirmation in an interactive session and raise an error in a
#'   non-interactive session. Set to `TRUE` to replace the file or `FALSE` to
#'   raise an error without prompting.
#'
#' @returns
#'   Invisibly returns the path to the merged ZIP file, or `NULL` if the user
#'   declines or cancels the overwrite prompt.
#'
#' @examples
#' \dontrun{
#' merge_split_zip("MB0001_2026_2025_38.zip.001")
#' }
#'
#' @export
merge_split_zip <- function(
  path,
  output_dir = "",
  quiet = FALSE,
  overwrite = NULL
) {
  if (
    !is.character(path) || length(path) != 1L ||
    is.na(path) || !endsWith(path, ".zip.001")
  ) {
    stop("`path` must be a path to a '.zip.001' file.", call. = FALSE)
  }

  if (identical(output_dir, "")) {
    output_dir <- dirname(path)
  }

  if (
    !file.exists(path) || dir.exists(path)
  ) {
    stop("File does not exist: ", path, call. = FALSE)
  }

  if (
    !is.character(output_dir) || length(output_dir) != 1L ||
    is.na(output_dir) || !dir.exists(output_dir)
  ) {
    stop("`output_dir` must be an existing directory.", call. = FALSE)
  }

  if (
    !is.logical(quiet) || length(quiet) != 1L ||
    is.na(quiet)
  ) {
    stop("`quiet` must be TRUE or FALSE.", call. = FALSE)
  }

  if (!is.null(overwrite) &&
      (!is.logical(overwrite) || length(overwrite) != 1L || is.na(overwrite))) {
    stop("`overwrite` must be TRUE, FALSE, or NULL.", call. = FALSE)
  }

  base_path <- sub("\\.001$", "", path)
  input_dir <- dirname(base_path)

  parts <- list.files(
    input_dir,
    pattern = "\\.zip\\.[0-9]{3}$",
    full.names = TRUE
  )

  parts <- parts[
    startsWith(
      basename(parts),
      paste0(basename(base_path), ".")
    )
  ]

  parts <- sort(parts)

  if (
    length(parts) == 0L ||
    !identical(
      basename(parts),
      sprintf("%s.%03d", basename(base_path), seq_along(parts))
    )
  ) {
    stop("Split ZIP files are missing or not consecutive.", call. = FALSE)
  }

  output_file <- file.path(
    output_dir,
    basename(base_path)
  )

  display_path <- abbreviate_home_path(output_file)
  if (dir.exists(output_file)) {
    stop("Output path is a directory: ", display_path, call. = FALSE)
  }

  if (file.exists(output_file) && !isTRUE(overwrite)) {
    if (!is.null(overwrite) || !interactive()) {
      stop(
        "Output file already exists: ", display_path,
        ". Set `overwrite = TRUE` to replace it.",
        call. = FALSE
      )
    }

    overwrite <- utils::askYesNo(
      paste0("Overwrite existing ZIP file ", display_path, "?"),
      default = FALSE
    )
    if (!isTRUE(overwrite)) {
      return(invisible(NULL))
    }
  }

  temp_file <- tempfile(
    pattern = "split_zip_",
    tmpdir = output_dir
  )

  on.exit(unlink(temp_file), add = TRUE)

  if (!file.create(temp_file)) {
    stop("Failed to create a temporary file.", call. = FALSE)
  }

  # Merge files
  for (part in parts) {
    if (!quiet) {
      message("Merging: ", basename(part))
    }

    if (!isTRUE(file.append(temp_file, part))) {
      stop("Failed to append file: ", part, call. = FALSE)
    }
  }

  if (!is_readable_zip(temp_file)) {
    stop("The merged ZIP is incomplete or invalid. Check that all parts are present.", call. = FALSE)
  }

  # Save merged ZIP file
  if (!isTRUE(overwrite) && file.exists(output_file)) {
    stop("Output file already exists: ", display_path, call. = FALSE)
  }
  if (!file.rename(temp_file, output_file)) {
    stop("Failed to save merged ZIP file.", call. = FALSE)
  }

  if (!quiet) {
    message("Merge complete: ", display_path)
  }

  invisible(output_file)
}

abbreviate_home_path <- function(
  path
) {
  home <- path.expand("~")
  display_path <- path
  if (.Platform$OS.type == "windows") {
    home <- chartr("\\", "/", home)
    display_path <- chartr("\\", "/", display_path)
  }

  home_prefix <- paste0(sub("/+$", "", home), "/")
  if (startsWith(display_path, home_prefix)) {
    return(paste0("~/", substring(display_path, nchar(home_prefix) + 1L)))
  }

  path
}

is_nonempty_file <- function(
  path
) {
  info <- file.info(path)
  isTRUE(!info$isdir & info$size > 0)
}

is_readable_zip <- function(
  path
) {
  if (!is_nonempty_file(path)) {
    return(FALSE)
  }

  tryCatch(
    isTRUE(nrow(utils::unzip(path, list = TRUE)) > 0L),
    warning = \(w) FALSE,
    error = \(e) FALSE
  )
}
