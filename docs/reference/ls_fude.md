# List the contents of Fude or land improvement project polygon data

`ls_fude()` summarizes the contents of a polygon data object returned by
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).
It reports the data name, issue or data year, agricultural community
reference year (`rcom_year`), local government code, prefecture and
municipality names in Japanese and romaji, and number of records.

## Usage

``` r
ls_fude(data)
```

## Arguments

- data:

  Fude or land improvement project polygon data returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
  or read with
  [`sf::read_sf()`](https://r-spatial.github.io/sf/reference/st_read.html).
  Accepts a data frame or list of data frames with a `polygon_uuid` or
  `uuid` column.

## Value

A data frame with one row per combination of data name, issue or data
year, agricultural community reference year, and local government code.
`n_polygons` gives the number of records. Fude Polygon layers use
`issue_year`, and land improvement project layers use `data_year`. Mixed
input includes both year columns. The output places `pref_romaji` after
`pref_name` and the year columns at the end. Missing years are reported
as `NA`. Missing local government codes are derived from valid community
keys when available.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
