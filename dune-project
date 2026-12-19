(lang dune 3.18)
(name typed-webview)

(generate_opam_files true)

(package
 (name typed-webview)
 (synopsis "Typed, traceable WebView boundary for OCaml applications")
 (description
  "An OCaml application runtime that owns the WebView boundary, lifecycle,\ndispatch, typed commands, structured errors, and tracing.")
 (license MIT)
 (authors "iwabuchi404")
 (maintainers "iwabuchi404")
 (source (github iwabuchi404/typed-webview))
 (documentation "https://github.com/iwabuchi404/typed-webview/tree/main/docs")
 (depends
  (ocaml (>= "5.4"))
  dune
  (yojson (>= "3.0"))
  (atd (and (>= "4.2") :build))
  (atdml (and (>= "4.2") :build))
  (atdts (and (>= "4.2") :build))
  conf-c++
  (conf-pkg-config (and :build (= :os "linux")))
  (conf-gtk3-webkit (= :os "linux"))
  (conf-mingw-w64-g++-x86_64 (and (= :os "win32") (= :arch "x86_64")))))
