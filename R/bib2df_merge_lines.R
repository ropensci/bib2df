#' @importFrom stringr str_detect
#' @importFrom stringr str_split
#' @importFrom stringr str_squish
#' @importFrom dplyr last
#' @importFrom stats na.omit
#' @title Export a BibTeX \code{tibble} to a .bib file
#' @description The BibTeX \code{tibble} is written to a .bib file
#' @param bib a \code{tibble}, in the format as returned by \code{\link{bib2df}}.
#' @return \code{file} as a character string, invisibly.
#' @references \url{http://www.bibtex.org/Format/}
#' @noRd

bib2df_merge_lines <- function(bib) {
  if (length(bib) == 0L) {
    return(bib)
  }

  # Scan a brace-delimited segment; stop and return trailing text once depth hits 0.
  scan_braces <- function(text, start_depth) {
    chars <- strsplit(text, "", fixed = TRUE)[[1L]]
    d <- start_depth
    escaped <- FALSE
    n <- length(chars)
    for (i in seq_len(n)) {
      ch <- chars[i]
      if (escaped) {
        escaped <- FALSE
      } else if (ch == "\\") {
        escaped <- TRUE
      } else if (ch == "{") {
        d <- d + 1L
      } else if (ch == "}") {
        d <- d - 1L
        if (d <= 0L) {
          rest <- if (i < n) paste(chars[(i + 1L):n], collapse = "") else ""
          return(list(closed = TRUE, depth = 0L, rest = rest))
        }
      }
    }
    return(list(closed = FALSE, depth = d, rest = ""))
  }

  # Scan a quote-delimited segment after its opening quote; stop on unescaped '"'.
  scan_quotes <- function(text) {
    chars <- strsplit(text, "", fixed = TRUE)[[1L]]
    escaped <- FALSE
    n <- length(chars)
    for (i in seq_len(n)) {
      ch <- chars[i]
      if (escaped) {
        escaped <- FALSE
      } else if (ch == "\\") {
        escaped <- TRUE
      } else if (ch == '"') {
        rest <- if (i < n) paste(chars[(i + 1L):n], collapse = "") else ""
        return(list(closed = TRUE, rest = rest))
      }
    }
    return(list(closed = FALSE, rest = ""))
  }

  squish_field_line <- function(line) {
    eq_pos <- regexpr("=", line, fixed = TRUE)
    if (eq_pos > 0L) {
      lhs <- trimws(substr(line, 1L, eq_pos - 1L), which = "right")
      rhs <- str_squish(substr(line, eq_pos + 1L, nchar(line)))
      return(paste(lhs, rhs, sep = " = "))
    }
    return(line)
  }

  out <- character(0L)
  mode <- "idle"
  buf <- character(0L)
  depth <- 0L

  flush_buf <- function() {
    merged <- paste(trimws(buf), collapse = " ")
    out <<- c(out, squish_field_line(merged))
    buf <<- character(0L)
    mode <<- "idle"
    depth <<- 0L
  }

  after_segment <- function(rest) {
    trimmed <- sub("^\\s+", "", rest)
    if (substr(trimmed, 1L, 1L) == "#") {
      start_value(substr(trimmed, 2L, nchar(trimmed)))
    } else {
      flush_buf()
    }
  }

  start_value <- function(text) {
    trimmed <- sub("^\\s+", "", text)
    if (!nzchar(trimmed)) {
      mode <<- "pending"
      return()
    }
    first_ch <- substr(trimmed, 1L, 1L)
    if (first_ch == "{") {
      b <- scan_braces(trimmed, 0L)
      if (b$closed) {
        after_segment(b$rest)
      } else {
        mode <<- "braces"
        depth <<- b$depth
      }
    } else if (first_ch == '"') {
      q <- scan_quotes(substr(trimmed, 2L, nchar(trimmed)))
      if (q$closed) {
        after_segment(q$rest)
      } else {
        mode <<- "quotes"
      }
    } else {
      rest <- sub("^[^[:space:],}#]+", "", trimmed)
      after_segment(rest)
    }
  }

  handle_idle_line <- function(line) {
    if (grepl("^\\s*@", line) || grepl("^\\s*%", line) || grepl("^\\s*$", line)) {
      out <<- c(out, line)
    } else if (grepl("^\\s*[[:alnum:]_-]+\\s*=", line)) {
      buf <<- line
      eq_pos <- regexpr("=", line, fixed = TRUE)
      start_value(substr(line, eq_pos + 1L, nchar(line)))
    } else {
      out <<- c(out, line)
    }
  }

  for (line in bib) {
    if (mode == "idle") {
      handle_idle_line(line)
    } else if (mode == "pending") {
      if (grepl("^\\s*@|^\\s*\\}|^\\s*[[:alnum:]_-]+\\s*=", line)) {
        flush_buf()
        handle_idle_line(line)
      } else {
        buf <- c(buf, line)
        if (!grepl("^\\s*$", line)) {
          start_value(line)
        }
      }
    } else if (grepl("^\\s*@", line)) {
      # Flush unclosed field on entry boundary so subsequent entries stay intact.
      flush_buf()
      handle_idle_line(line)
    } else if (mode == "braces") {
      buf <- c(buf, line)
      b <- scan_braces(line, depth)
      if (b$closed) {
        after_segment(b$rest)
      } else {
        depth <- b$depth
      }
    } else if (mode == "quotes") {
      buf <- c(buf, line)
      q <- scan_quotes(line)
      if (q$closed) {
        after_segment(q$rest)
      }
    }
  }

  if (length(buf) > 0L) {
    flush_buf()
  }

  return(out)
}
