# Build directed Compressed Sparse Row (CSR) graph representation.

Build directed Compressed Sparse Row (CSR) graph representation.

## Usage

``` r
rust_build_directed_csr(n_nodes, u, v, wt_uv, wt_vu, wl)
```

## Arguments

- n_nodes:

  Number of nodes in the graph (0-indexed: 0..n-1).

- u:

  From-node vector (0-indexed).

- v:

  To-node vector (0-indexed).

- wt_uv:

  Travel time in seconds from u to v.

- wt_vu:

  Travel time in seconds from v to u.

- wl:

  Physical length in meters for each edge.

## Value

A named `list` containing directed CSR arrays and connected-component
summaries.
