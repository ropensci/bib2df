context("Import .bib to tibble")

bib <- bib2df(system.file("extdata", "bib2df_testfile_3.bib", package = "bib2df"))

test_that("bib imported as tibble", {
  expect_true(inherits(bib, "tbl"))
})

test_that("bib has correct names", {
  expect_true(all(names(bib2df:::empty) %in% names(bib)))
})

test_that("bib has correct dimensions", {
  expect_true(nrow(bib) == 3L)
  expect_true(ncol(bib) >= 25L)
})

context("Import .bib with one entry to tibble")

bib1 <- bib2df(system.file("extdata", "bib2df_testfile_2.bib", package = "bib2df"))

test_that("bib imported as tibble", {
  expect_true(inherits(bib1, "tbl"))
})

test_that("bib has correct names", {
  expect_true(all(names(bib2df:::empty) %in% names(bib1)))
})

test_that("bib has correct dimensions", {
  expect_true(nrow(bib1) == 1L)
  expect_true(ncol(bib1) >= 25L)
})

# context("Export .tbl to .bib")
#
# test_that("df2bib() works", {
#   expect_true(file.exists(df2bib(bib, bib2 <- tempfile())))
#   expect_true(identical(bib, bib2df(bib2)))
#   expect_true(identical(readChar(x <- df2bib(bib, tempfile()), 1), "@"))
# })

context("Helper functions")

test_that("capitalize() works", {
  expect_true(capitalize("TEST") == "Test")
  expect_true(capitalize("Test") == "Test")
})

test_that("na_replace() works", {
  df <- data.frame(a = NA, b = 1)
  expect_true(na_replace(df)$a[1] == "")
})

context("Error messages and exception handling")

test_that("df2bib() throws error messages", {
  df <- data.frame()
  expect_error(df2bib(df, 1234),
               "Invalid file path: Non-character supplied.",
               fixed = TRUE)
  expect_error(df2bib(df, "/not/a/valid/file/location.bib"),
               "Invalid file path: File is not writeable.",
               fixed = TRUE)
})

test_that("bib2df() throws error messages", {
  expect_error(bib2df(4),
               "Invalid file path: Non-character supplied.",
               fixed = TRUE)
  expect_error(bib2df("/a/n/y/where/any.bib"),
               "Invalid file path: File is not readable.",
               fixed = TRUE)

})

test_that("bib2df() returns 'empty' data.frame", {
  write("", t <- tempfile())
  expect_true(identical(bib2df(t), bib2df:::empty))
})

context("Allow symbols in fields, especially @ and =")

test_that("bib2df() allows '@' and '=' in fields", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_1.bib", package = "bib2df"))
  expect_true(identical(bib$TITLE[1], "The C@C60 endohedral complex"))
  expect_true(identical(bib$ABSTRACT[1], "Foo bar (F-st = 0.81, P < 0.001) bla bla."))
})

context("Issue #29")

test_that("Issue #29", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_issue_29.bib", package = "bib2df"))
  expect_true(identical(bib$TITLE[1], "A grammar of the {Kuku} {Yalanji} language of north {Queensland}"))
  expect_true(identical(bib$ADDRESS[2], "Cambridge"))
})

context("Allow for tags with _ and without spaces before =")

test_that("bib2df() allows any number of blanks before =", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_4.bib", package = "bib2df"))
  supplied_cols <- c("AUTHOR", "TITLE", "JOURNAL", "YEAR", "ABSTRACT")
  expect_false(any(is.na(bib[supplied_cols])))
})

test_that("bib2df() allows for _ in tab name", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_4.bib", package = "bib2df"))
  supplied_col <- "AUTHOR_KEYWORDS"
  expect_false(any(is.na(bib[supplied_col])))
})

context("Issue #31")

test_that("Issue #31", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_issue_31.bib", package = "bib2df"),
                merge_lines = TRUE)
  expect_false(is.na(bib$AUTHOR[1]))
  expect_false(identical(bib$AUTHOR[1], ""))
  expect_false(is.na(bib$TITLE[1]))
  expect_false(identical(bib$TITLE[1], ""))
  expect_false(is.na(bib$ABSTRACT[1]))
  expect_false(identical(bib$ABSTRACT[1], ""))
})

context("Issue #71")

test_that("Issue #71 multiline abstract with {{]}} and equals parses cleanly", {
  bib <- expect_warning(
    bib2df(system.file("extdata", "bib2df_testfile_issue_71.bib", package = "bib2df")),
    NA
  )
  expect_equal(nrow(bib), 1L)
  expect_false("WE" %in% names(bib))
  expect_false("RESULTS" %in% names(bib))
  expect_identical(bib$BIBTEXKEY[1], "enlighten209824")
  expect_identical(bib$YEAR[1], 2020)
  expect_true(grepl("^Objective:", bib$ABSTRACT[1]))
  expect_true(grepl("96\\.7\\\\%\\{\\{\\]\\}\\}", bib$ABSTRACT[1]))
  expect_true(grepl("age\\{\\$\\\\ge\\$\\}", bib$ABSTRACT[1]))
  expect_true(grepl("Interpretation:.*patient group\\.$", bib$ABSTRACT[1]))
})

test_that("bib2df() preserves fields with '=' and unbraced lines when merge_lines = TRUE", {
  bib <- bib2df(system.file("extdata", "bib2df_testfile_1.bib", package = "bib2df"),
                merge_lines = TRUE)
  expect_identical(bib$ABSTRACT[1], "Foo bar (F-st = 0.81, P < 0.001) bla bla.")
  expect_identical(bib$URL[2], "http://journal.r-project.org/archive/2011-1/RJournal_2011-1_Cook.pdf")

  tmp <- tempfile(fileext = ".bib")
  on.exit(unlink(tmp), add = TRUE)
  writeLines(c(
    "@article{key1,",
    "  author = {Doe, Jane},",
    "  abstract = {Threshold age{$\\ge$}",
    "  75 years with {{]}} and x = 1.",
    "",
    "  Second paragraph.}",
    "}"
  ), tmp)
  res <- bib2df(tmp)
  expect_identical(
    res$ABSTRACT[1],
    "Threshold age{$\\ge$} 75 years with {{]}} and x = 1. Second paragraph."
  )
})

test_that("bib2df_merge_lines() handles '#' concatenation across single and multiline segments", {
  check_entry <- function(field_lines) {
    tmp <- tempfile(fileext = ".bib")
    on.exit(unlink(tmp), add = TRUE)
    writeLines(c(
      "@article{k1,",
      field_lines,
      "  author = {Doe, Jane},",
      "  year = {2021}",
      "}"
    ), tmp)
    expect_warning(res <- bib2df(tmp), NA)
    expect_identical(res$AUTHOR[[1]], "Doe, Jane")
    expect_identical(res$YEAR[1], 2021)
    res
  }

  check_entry('  note = "foo" # bar,')

  r_brace <- check_entry(c(
    '  note = "foo" # {bar',
    '  baz},'
  ))
  expect_identical(r_brace$NOTE[1], "bar baz")

  r_qbrace <- check_entry('  title = {a} # "x {y",')
  expect_identical(r_qbrace$TITLE[1], "a")

  check_entry(c(
    '  title = {Part one} #',
    '  {Part two},'
  ))
  check_entry(c(
    '  title = {Part',
    '  one} #',
    '  {Part two},'
  ))
  check_entry(c(
    '  title = {Part one} # "Part',
    '  two",'
  ))
  check_entry(c(
    '  note = "a" # "b',
    '  c",'
  ))

  merged <- bib2df:::bib2df_merge_lines(c(
    '@article{k1,',
    '  title = {Part one} #',
    '  {Part two},',
    '  note = "a" # "b',
    '  c",',
    '  abstract = {Part',
    '  one} # "Part',
    '  two",',
    '}'
  ))
  expect_true(any(grepl('^title = \\{Part one\\} # \\{Part two\\},$', merged)))
  expect_true(any(grepl('^note = "a" # "b c",$', merged)))
  expect_true(any(grepl('^abstract = \\{Part one\\} # "Part two",$', merged)))
})
