resolve_fude_release <- function(
  issue_year,
  rcom_reference_year
) {
  default_issue_year <- 2026L
  default_rcom_reference_year <- 2025L

  if (is.null(issue_year)) {
    issue_year <- default_issue_year
  }
  if (length(issue_year) != 1L || is.na(issue_year) || !grepl("^[0-9]{4}$", issue_year)) {
    stop("`issue_year` must be a single four-digit year.", call. = FALSE)
  }
  issue_year <- as.integer(issue_year)

  if (is.null(rcom_reference_year)) {
    if (issue_year != default_issue_year) {
      stop("Specify `rcom_reference_year` when downloading the ", issue_year, " release.", call. = FALSE)
    }
    rcom_reference_year <- default_rcom_reference_year
  }

  list(issue_year = issue_year, rcom_reference_year = rcom_reference_year)
}

get_fude <- function(
  pref_code,
  issue_year,
  rcom_reference_year,
  quiet,
  cache_dir = getwd(),
  download = utils::download.file
) {
  split <- !(issue_year %in% c(2024L, 2025L))
  base_url <- if (split) {
    "https://www.maff.go.jp/j/tokei/census/shuraku_data"
  } else {
    "https://www.machimura.maff.go.jp/shurakudata"
  }

  archive_name <- sprintf("MB0001_%s_%s_%02d.zip", issue_year, rcom_reference_year, as.integer(pref_code))
  url <- paste(base_url, rcom_reference_year, "mb", archive_name, sep = "/")
  archive <- file.path(cache_dir, archive_name)

  if (is_readable_zip(archive)) {
    return(archive)
  }

  if (!split) {
    download_fude_file(url, archive, quiet, download, validate_zip = TRUE)
    return(archive)
  }

  # Append each part once and stop as soon as the ZIP directory can be read.
  assembled <- tempfile(pattern = "fude_zip_", tmpdir = cache_dir, fileext = ".zip")
  on.exit(unlink(assembled), add = TRUE)
  if (!file.create(assembled)) {
    stop("Could not create a temporary ZIP in ", cache_dir, ".", call. = FALSE)
  }

  for (i in seq_len(999L)) {
    suffix <- sprintf(".%03d", i)
    part <- paste0(archive, suffix)
    if (!is_nonempty_file(part)) {
      download_fude_file(paste0(url, suffix), part, quiet, download)
    }

    if (!isTRUE(file.append(assembled, part))) {
      stop("Could not append ZIP part: ", part, call. = FALSE)
    }
    if (is_readable_zip(assembled)) {
      if (!file.rename(assembled, archive) && !is_readable_zip(archive)) {
        stop("Could not save merged ZIP: ", archive, call. = FALSE)
       }

      return(archive)
    }
  }

  stop("No complete ZIP found after reading 999 parts for ", archive_name, ".", call. = FALSE)
}

get_land_improvement <- function(
  pref_code,
  project_type,
  rcom_reference_year,
  quiet,
  cache_dir = getwd(),
  download = utils::download.file
) {
  data_year <- 2024L
  reference_year <- 2025L
  if (!is.null(rcom_reference_year) && rcom_reference_year != reference_year) {
    stop("Land improvement project downloads use `rcom_reference_year = 2025`.", call. = FALSE)
  }

  national <- project_type == "national"
  prefix <- if (national) "MC0001" else "MC0002"
  archive_name <- sprintf("%s_%d_%d_%s.zip", prefix, data_year, reference_year, pref_code)
  archive <- file.path(cache_dir, archive_name)
  if (is_readable_zip(archive)) {
    return(archive)
  }

  # Prefectures without a ZIP on the MAFF download page for this release.
  unpublished <- if (national) c("13", "14", "30") else "13"
  if (pref_code %in% unpublished) {
    stop(
      "MAFF does not list a ", project_type, " land improvement project ZIP for prefecture ",
      pref_code, " in the 2024 source data.", call. = FALSE
    )
  }

  url <- paste("https://www.maff.go.jp/j/tokei/census/shuraku_data", reference_year, "mc", archive_name, sep = "/")
  download_fude_file(url, archive, quiet, download, validate_zip = TRUE)
  archive
}

download_fude_file <- function(
  url,
  destination,
  quiet,
  download,
  validate_zip = FALSE
) {
  temp_file <- tempfile(pattern = "fude_download_", tmpdir = dirname(destination))
  on.exit(unlink(temp_file), add = TRUE)

  download_failed <- function(cnd) {
    stop("Could not download ", basename(destination), ": ", conditionMessage(cnd), call. = FALSE)
  }
  status <- tryCatch(
    download(url, temp_file, mode = "wb", quiet = quiet),
    warning = download_failed,
    error = download_failed
  )
  if (!isTRUE(status == 0L) || !is_nonempty_file(temp_file)) {
    stop("Could not download a complete file: ", basename(destination), call. = FALSE)
  }
  if (validate_zip && !is_readable_zip(temp_file)) {
    stop("The downloaded ZIP could not be read: ", basename(destination), call. = FALSE)
  }
  if (!file.rename(temp_file, destination)) {
    stop("Could not save downloaded file: ", destination, call. = FALSE)
  }

  invisible(destination)
}
