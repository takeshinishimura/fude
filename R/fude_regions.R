get_pref_code <- function(
  data
) {
  if (length(data) != 1L || is.na(data)) {
    stop("Supply a single prefecture name or code.", call. = FALSE)
  }

  value <- trimws(as.character(data), whitespace = "[\\h\\v]")
  if (grepl("^0*[0-9]{1,2}$", value)) {
    value <- sprintf("%02d", as.integer(value))
  }

  table <- fude::pref_code_table
  if (value %in% table$pref) {
    return(value)
  }

  index <- match(value, table$pref_name)
  if (is.na(index)) {
    short_names <- sub("(\u90FD|\u5E9C|\u770C)$", "", table$pref_name)
    index <- match(value, short_names)
  }
  if (is.na(index)) {
    stop("Invalid prefecture name or code: ", value, call. = FALSE)
  }

  table$pref[index]
}

fude_to_pref_code <- function(
  data
) {
  if (is.character(data)) {
    values <- trimws(data, whitespace = "[\\h\\v]")
    has_region_code <- grepl("^[0-9]{5}([0-9]?|[0-9-]{5})$", values)
    values[has_region_code] <- substr(values[has_region_code], 1L, 2L)
  } else if (is.numeric(data)) {
    values <- data
  } else {
    codes <- fude_to_lg_code(add_local_government_cd(data))
    values <- substr(trimws(codes), 1L, 2L)
    values <- values[!is.na(values) & nzchar(values)]
  }

  unique(vapply(unique(values), get_pref_code, character(1), USE.NAMES = FALSE))
}

fude_to_lg_code <- function(
  data
) {
  if (is.data.frame(data)) {
    codes <- data[["local_government_cd"]]
    if (!is.numeric(codes)) {
      return(as.character(codes))
    }

    valid <- is.finite(codes) & codes == trunc(codes) & codes >= 0 & codes < 1e6
    formatted <- rep(NA_character_, length(codes))
    formatted[valid] <- sprintf("%06.0f", codes[valid])
    return(formatted)
  }

  if (is.list(data)) {
    return(unlist(lapply(data, fude_to_lg_code), use.names = FALSE))
  }

  character()
}

modulus11 <- function(
  data
) {
  code5 <- substr(as.character(data), start = 1, stop = 5)

  invalid <- is.na(code5) | !grepl("^\\d{5}$", code5)

  digits <- strsplit(code5, "", fixed = TRUE)
  digits[invalid] <- list(rep(NA_character_, 5))

  digits <- do.call(rbind, lapply(digits, as.numeric))
  weights <- c(6, 5, 4, 3, 2)

  remainder <- as.vector((digits %*% weights) %% 11)

  check_digit <- ifelse(
    is.na(remainder),
    NA_integer_,
    ifelse(
      remainder == 0,
      1,
      ifelse(remainder == 1, 0, ifelse(remainder == 10, 1, 11 - remainder))
    )
  )

  return(paste0(code5, check_digit))
}

add_local_government_cd_to_df <- function(
  data
) {
  if (!is.data.frame(data)) {
    return(data)
  }

  if ("local_government_cd" %in% names(data)) {
    return(data)
  }

  key_col <- names(data)[tolower(names(data)) == "key"]

  if (length(key_col) == 0) {
    return(data)
  }

  data$local_government_cd <- modulus11(data[[key_col]])

  return(data)
}

add_local_government_cd <- function(
  data
) {
  if (is.data.frame(data)) {
    return(add_local_government_cd_to_df(data))
  }

  if (is.list(data)) {
    return(lapply(data, add_local_government_cd_to_df))
  }

  return(data)
}

find_key <- function(
  city = NULL,
  kcity = "",
  rcom = "",
  rcom_year = 2020L
) {
  if (length(rcom_year) != 1L || !rcom_year %in% fude::rcom_year_id$rcom_year) {
    stop(
      "No lookup table for this agricultural community reference year.",
      call. = FALSE
    )
  }

  fude::rcom_year_id |>
    dplyr::filter(.data$rcom_year == !!rcom_year) |>
    dplyr::left_join(fude::rcom_id_table, by = "id") |>
    filter_region_names(city, kcity, rcom) |>
    dplyr::pull(.data$key) |>
    unique()
}

filter_region_names <- function(data, city, kcity, rcom) {
  strip_jp_suffix <- function(x) {
    sub("(\u5e02|\u533a|\u753a|\u6751)$", "", x)
  }

  strip_kana_suffix <- function(x) {
    sub("(\u3057|\u304f|\u3061\u3087\u3046|\u307e\u3061|\u305d\u3093|\u3080\u3089)$", "", x)
  }

  non_empty <- function(x) {
    x[!is.na(x) & nzchar(x)]
  }

  city_vec <- non_empty(city)
  kcity_vec <- non_empty(kcity)
  rcom_vec <- non_empty(rcom)

  target_codes <- city_vec[grepl("^\\d+$", city_vec)]
  target_kanji <- strip_jp_suffix(city_vec)
  target_kana <- strip_kana_suffix(city_vec)
  target_romaji <- remove_romaji_suffix(city_vec)

  data |>
    dplyr::filter(
      if (length(city_vec) == 0L) {
        TRUE
      } else {
        (.data$local_government_cd %in% target_codes) |
          (strip_jp_suffix(.data$city_name) %in% target_kanji) |
          (strip_kana_suffix(.data$city_kana) %in% target_kana) |
          (remove_romaji_suffix(.data$city_romaji) %in% target_romaji)
      },
      if (length(kcity_vec) == 0L) {
        TRUE
      } else {
        Reduce(
          `|`,
          lapply(kcity_vec, \(i) grepl(i, .data$kcity_name, perl = TRUE))
        )
      },
      if (length(rcom_vec) == 0L) {
        TRUE
      } else {
        Reduce(
          `|`,
          lapply(rcom_vec, \(i) grepl(i, .data$rcom_name, perl = TRUE))
        )
      }
    )
}

get_lg_name <- function(
  matching_codes,
  romaji = NULL
) {
  matching_idx <- match(matching_codes, fude::lg_code_table$lg_code)

  if (is.null(romaji)) {
    x <- fude::lg_code_table$city_kanji[matching_idx]
  } else {
    x <- fude::lg_code_table$romaji[matching_idx]

    if (identical(romaji, "lower")) {
      x <- tolower(x)
    } else if (identical(romaji, "title")) {
      unique_string <- "uniquestring"
      tmp <- gsub("-", unique_string, x)
      tmp <- gsub("_", " ", tmp)
      x <- tools::toTitleCase(tolower(tmp))
      x <- gsub(unique_string, "-", x)
      x <- gsub(" ", "_", x)
    }
  }

  return(x)
}

remove_romaji_suffix <- function(
  x
) {
  gsub(
    "-SHI|-KU|-CHO|-MACHI|-SON|-MURA",
    "",
    x,
    ignore.case = TRUE
  )
}
