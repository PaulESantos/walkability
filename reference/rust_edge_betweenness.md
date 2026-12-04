# Compute exact or radius-bounded weighted edge betweenness centrality in parallel (Brandes).

Compute exact or radius-bounded weighted edge betweenness centrality in
parallel (Brandes).

## Usage

``` r
rust_edge_betweenness(
  n_nodes,
  u,
  v,
  wt,
  directed,
  cutoff,
  origin_weights,
  dest_weights,
  num_threads
)
```

## Arguments

- n_nodes:

  Number of nodes in the graph (0-indexed: 0..n-1).

- u:

  From-node vector (0-indexed, length m).

- v:

  To-node vector (0-indexed, length m).

- wt:

  Edge impedance/length vector (positive, length m).

- directed:

  Logical; if FALSE, treats each edge as bidirectional and divides
  undirected pair counts by 2.

- cutoff:

  Maximum path weight cutoff (`<= 0` for unbounded global betweenness).

- origin_weights:

  Node origin weights (length n_nodes).

- dest_weights:

  Node destination weights (length n_nodes).

- num_threads:

  Number of Rayon worker threads (\>= 1).

## Value

Numeric vector of length `m` giving edge betweenness for each input
edge.
