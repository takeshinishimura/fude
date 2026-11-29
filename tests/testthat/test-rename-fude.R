test_that("rename_fude() renames municipality and prefecture layers", {
  layer <- data.frame(polygon_uuid = "parcel")
  data <- list(
    "2026_382019" = layer,
    "382078" = layer,
    "MB0001_2026_2025_38" = layer,
    "2026_999999" = layer,
    "custom_layer" = layer
  )

  renamed <- rename_fude(data)
  expect_identical(
    names(renamed),
    c("2026_\u677e\u5c71\u5e02", "\u5927\u6d32\u5e02", "MB0001_2026_2025_\u611b\u5a9b\u770c",
      "2026_999999", "custom_layer")
  )
  expect_identical(unname(renamed), unname(data))
  expect_identical(
    names(rename_fude(data, suffix = FALSE, romaji = "title")),
    c("2026_Matsuyama", "Ozu", "MB0001_2026_2025_Ehime", "2026_999999", "custom_layer")
  )
  expect_identical(
    names(rename_fude(data, romaji = "upper"))[1:3],
    c("2026_MATSUYAMA-SHI", "OZU-SHI", "MB0001_2026_2025_EHIME")
  )
  expect_identical(
    names(rename_fude(data, romaji = "lower"))[1:3],
    c("2026_matsuyama-shi", "ozu-shi", "MB0001_2026_2025_ehime")
  )
  expect_error(rename_fude(data, romaji = "invalid"), "`romaji` must be")
})

test_that("rename_fude() distinguishes same-name municipalities and keeps existing names", {
  layer <- data.frame(polygon_uuid = "parcel")
  data <- list(
    "012335" = layer,
    "072133" = layer,
    "Date-shi" = layer,
    "Date-shi [012335]" = layer
  )

  renamed <- rename_fude(data, romaji = "title")
  expect_identical(
    names(renamed),
    c("Date-shi [012335]_1", "Date-shi [072133]", "Date-shi", "Date-shi [012335]")
  )
  expect_identical(rename_fude(renamed, romaji = "title"), renamed)
})
