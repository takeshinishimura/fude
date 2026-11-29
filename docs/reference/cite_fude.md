# Generate citation text for Fude Polygon data

`cite_fude()` generates citation text in Japanese and English from Fude
Polygon data and related boundary data.

## Usage

``` r
cite_fude(data)
```

## Arguments

- data:

  A data frame or a list, possibly nested, of data frames containing
  `issue_year` or `boundary_data_year`. Use `list(polygons, boundaries)`
  to cite both datasets together. Missing and blank years are ignored.
  Supply at least one known year.

## Value

A list with two elements: `ja` for Japanese citation text and `en` for
English citation text.

## Examples

``` r
polygons <- data.frame(issue_year = 2026L)
boundaries <- data.frame(boundary_data_year = 2025L)
cite_fude(list(polygons, boundaries))$en
#> [1] "Adapted from \"Fude Polygon Data (released in FY 2026)\" and \"Agricultural Community Boundary Data (FY 2025)\", published by the Ministry of Agriculture, Forestry and Fisheries."
```
