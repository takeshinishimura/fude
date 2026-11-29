test_that("shiny_fude() accepts the layers returned by read_fude()", {
  skip_if_not_installed("shiny", "1.5.0")
  skip_if_not_installed("leaflet")
  skip_if_not_installed("DT")

  path <- system.file("extdata", "castle.zip", package = "fude")
  layers <- read_fude(path, quiet = TRUE)
  viewer <- shiny_fude(layers)

  expect_named(viewer, c("ui", "server"))
  shiny::testServer(viewer$server, {
    session$flushReact()
    expect_length(visible_rows(), sum(vapply(layers, nrow, integer(1))))
    expect_match(as.character(output$mapfilter), "parcel-1", fixed = TRUE)
  })
})

test_that("shiny_fude() links selection without rebuilding the base map", {
  skip_if_not_installed("shiny", "1.5.0")
  skip_if_not_installed("leaflet")
  skip_if_not_installed("DT")

  ring <- rbind(c(132, 33), c(133, 33), c(133, 34), c(132, 34), c(132, 33))
  first <- sf::st_sf(
    polygon_uuid = "same-id", rcom_name = "First", issue_year = 2025L,
    geometry = sf::st_sfc(sf::st_polygon(list(ring)), crs = 4326)
  )
  first$centroid <- sf::st_sfc(sf::st_point(c(132.5, 33.5)), crs = 4326)
  second <- sf::st_transform(first, 3857)
  second$issue_year <- 2026L
  boundary <- sf::st_sf(rcom = "001", geometry = sf::st_geometry(first))
  viewer <- shiny_fude(list(fude = list(first, second), rcom = boundary), rcom = TRUE)

  shiny::testServer(viewer$server, {
    session$flushReact()
    initial_map <- output$mapfilter
    expect_match(as.character(initial_map), "boundary-1", fixed = TRUE)
    expect_match(as.character(initial_map), "parcel-2", fixed = TRUE)
    expect_false(grepl("centroid", as.character(output$table), fixed = TRUE))

    session$setInputs(mapfilter_shape_click = list(id = "boundary-1"))
    expect_identical(selected(), integer())

    session$setInputs(mapfilter_shape_click = list(id = "parcel-2"))
    expect_identical(visible_rows(), 2L)
    session$setInputs(mapfilter_shape_click = list(id = "parcel-1"))
    expect_identical(visible_rows(), 1:2)

    session$setInputs(table_rows_selected = 2L)
    expect_identical(visible_rows(), 2L)
    expect_identical(output$mapfilter, initial_map)

    session$setInputs(mapfilter_shape_click = list(id = "parcel-2"))
    expect_identical(selected(), integer())
    session$setInputs(mapfilter_shape_click = list(id = "parcel-1"))
    session$setInputs(clear_selection = 1L)
    expect_identical(visible_rows(), 1:2)
    expect_identical(output$mapfilter, initial_map)
  })
})
