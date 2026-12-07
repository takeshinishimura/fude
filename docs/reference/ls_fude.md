# List the contents of Fude Polygon data

`ls_fude()` summarizes the contents of a Fude Polygon data object
returned by
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).
It reports the data name, issue year, agricultural community reference
year (`rcom_reference_year`), local government code, prefecture and
municipality names, and number of records.

## Usage

``` r
ls_fude(data)
```

## Arguments

- data:

  A Fude Polygon data object returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
  or a data frame or list of data frames with a `polygon_uuid` column.

## Value

A data frame with one row per combination of data name, issue year,
agricultural community reference year, and local government code. The
`n_parcels` column gives the number of records. Missing years and local
government codes are reported as `NA` using the recorded columns only.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
