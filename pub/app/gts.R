# GTS launcher. In R:  source("https://astukas12.github.io/gts-reviews/pub/app/gts.R")
# Asks for your access code once, then downloads the current app and opens it. Nothing else to install or download.
local({
  base <- getOption("gts.base", "https://astukas12.github.io/gts-reviews/pub")
  need <- c("shiny", "data.table", "jsonlite", "openssl", "lpSolve", "fontawesome"); miss <- need[!vapply(need, requireNamespace, NA, quietly = TRUE)]
  if (length(miss)) { message("Installing: ", paste(miss, collapse = ", "));   # Windows and Mac: ready-built packages only, so R never asks to compile one (that needs extra tools customers do not have)
    utils::install.packages(miss, repos = "https://cloud.r-project.org", type = if (.Platform$pkgType == "source") "source" else "binary") }
  code_file <- file.path(path.expand("~"), ".gts_code")
  code <- getOption("gts.code", if (file.exists(code_file)) trimws(readLines(code_file, warn = FALSE)[1]) else "")
  if (!nzchar(code)) { code <- trimws(readline("GTS access code: ")); if (!nzchar(code)) stop("An access code is needed.", call. = FALSE); try(writeLines(code, code_file), silent = TRUE) }
  clean <- toupper(gsub("[^A-Za-z0-9]", "", code))
  key <- openssl::sha256(charToRaw(paste0("gts2027|key|", clean)))
  id <- substr(paste(as.character(openssl::sha256(charToRaw(paste0("gts2027|id|", clean)))), collapse = ""), 1, 16)
  get <- function(f, bin = FALSE) { p <- if (grepl("^https?://", base)) { t <- tempfile(); utils::download.file(paste0(base, "/app/", f, "?t=", as.integer(Sys.time())), t, mode = "wb", quiet = TRUE); t } else file.path(base, "app", f)
    if (bin) readBin(p, "raw", file.info(p)$size) else jsonlite::fromJSON(p, simplifyVector = FALSE) }
  dec <- function(x, k) withCallingHandlers(openssl::aes_gcm_decrypt(x[-(1:12)], k, x[1:12]),   # newer openssl warns on files sealed without a tag; harmless, keep the console clean
    warning = function(w) if (grepl("authentication tag", conditionMessage(w), fixed = TRUE)) invokeRestart("muffleWarning"))
  w <- get("app.ring.json")[[id]]
  if (is.null(w)) { unlink(code_file); stop("That access code is not active. Check the code, or message Andrew.", call. = FALSE) }
  raw_ <- dec(get("app.bin", TRUE), dec(openssl::base64_decode(w), key))
  con <- rawConnection(memDecompress(raw_, "xz")); bundle <- readRDS(con); close(con)
  dir <- file.path(tempdir(), "gts_app"); unlink(dir, recursive = TRUE)
  for (f in names(bundle$files)) { p <- file.path(dir, f); dir.create(dirname(p), showWarnings = FALSE, recursive = TRUE); writeBin(bundle$files[[f]], p) }
  options(gts.code = code, gts.pack_base = paste0(base, "/pack"))
  message("GTS ", bundle$version, " is opening in your browser. Close this R window to quit.")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  shiny::runApp(dir, launch.browser = getOption("gts.launch", TRUE), port = getOption("gts.port", NULL))
})
