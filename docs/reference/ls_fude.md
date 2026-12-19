# List the contents of Fude or land improvement project polygon data

`ls_fude()` summarizes the contents of a polygon data object returned by
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).
It reports the data name, issue or data year, agricultural community
reference year (`rcom_reference_year`), local government code,
prefecture and municipality names, and number of records.

## Usage

``` r
ls_fude(data)
```

## Arguments

- data:

  Fude or land improvement project polygon data returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
  or a data frame or list of data frames with a `polygon_uuid` or `uuid`
  column.

## Value

A data frame with one row per combination of data name, issue or data
year, agricultural community reference year, and local government code.
Fude Polygon counts are given in `n_parcels` by `issue_year`. Land
improvement project polygon counts are given in `n_polygons` by
`data_year`. Both sets of columns are included for mixed input. Missing
years and local government codes are reported as `NA` using the recorded
columns only.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
