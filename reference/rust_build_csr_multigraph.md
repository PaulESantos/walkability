# Build Compressed Sparse Row (CSR) multigraph representation preserving parallel edges and self-loops.

Build Compressed Sparse Row (CSR) multigraph representation preserving
parallel edges and self-loops.

## Usage

``` r
rust_build_csr_multigraph(n_nodes, u, v, wt, wl)
```

## Arguments

- n_nodes:

  Number of nodes in the graph (0-indexed: 0..n-1).

- u:

  From-node vector (0-indexed).

- v:

  To-node vector (0-indexed).

- wt:

  Travel time in seconds for each edge.

- wl:

  Physical length in meters for each edge.

## Value

A named `list` containing CSR arrays and connected-component summaries.
