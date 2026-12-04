use extendr_api::prelude::*;
use rayon::prelude::*;
use std::collections::HashMap;

/// Scratch memory structure for high-performance Dijkstra searches.
/// Reused across calls on each worker thread to avoid O(N) allocations per node.
struct DijkstraScratch {
    dt: Vec<f64>,
    dl: Vec<f64>,
    stamp: Vec<u32>,
    done: Vec<u32>,
    ht: Vec<f64>,
    hv: Vec<usize>,
    run: u32,
}

impl DijkstraScratch {
    fn new(n: usize) -> Self {
        Self {
            dt: vec![0.0; n],
            dl: vec![0.0; n],
            stamp: vec![0; n],
            done: vec![0; n],
            ht: Vec::with_capacity(4096),
            hv: Vec::with_capacity(4096),
            run: 1,
        }
    }

    #[inline(always)]
    fn next_run(&mut self) {
        if self.run == u32::MAX {
            self.stamp.fill(0);
            self.done.fill(0);
            self.run = 1;
        } else {
            self.run += 1;
        }
    }

    #[inline(always)]
    fn push_heap(&mut self, time: f64, node: usize) {
        let mut j = self.ht.len();
        self.ht.push(time);
        self.hv.push(node);
        while j > 0 {
            let p = (j - 1) / 2;
            if self.ht[p] <= self.ht[j] {
                break;
            }
            self.ht.swap(p, j);
            self.hv.swap(p, j);
            j = p;
        }
    }

    #[inline(always)]
    fn pop_heap(&mut self) -> (f64, usize) {
        let min_t = self.ht[0];
        let min_v = self.hv[0];
        let last_idx = self.ht.len() - 1;
        if last_idx > 0 {
            self.ht[0] = self.ht[last_idx];
            self.hv[0] = self.hv[last_idx];
            self.ht.truncate(last_idx);
            self.hv.truncate(last_idx);

            let size = self.ht.len();
            let mut i = 0;
            loop {
                let l = 2 * i + 1;
                let r = 2 * i + 2;
                let mut k = i;
                if l < size && self.ht[l] < self.ht[k] {
                    k = l;
                }
                if r < size && self.ht[r] < self.ht[k] {
                    k = r;
                }
                if k == i {
                    break;
                }
                self.ht.swap(i, k);
                self.hv.swap(i, k);
                i = k;
            }
        } else {
            self.ht.clear();
            self.hv.clear();
        }
        (min_t, min_v)
    }
}

/// Compute reachable walkable network length for one source node within cutoff seconds.
/// Implements exact partial-edge credit: edges crossing the isochrone boundary
/// contribute only the fraction reachable from its endpoints.
fn dijkstra_reachable_length_single(
    src: usize,
    head: &[usize],
    to: &[usize],
    wt: &[f64],
    wl: &[f64],
    cutoff: f64,
    scratch: &mut DijkstraScratch,
) -> f64 {
    scratch.next_run();
    let run = scratch.run;

    scratch.dt[src] = 0.0;
    scratch.stamp[src] = run;

    scratch.ht.clear();
    scratch.hv.clear();
    scratch.push_heap(0.0, src);

    let mut total_length: f64 = 0.0;
    let inf = f64::INFINITY;

    while !scratch.ht.is_empty() {
        let (t, u) = scratch.pop_heap();

        if scratch.done[u] == run {
            continue;
        }
        scratch.done[u] = run;

        let rem = cutoff - t; // remaining time budget at u (>= 0)

        let start = head[u];
        let end = head[u + 1];

        for i in start..end {
            let v = to[i];
            let w = wt[i];
            let edge_len = wl[i];

            if v == u {
                // Self-loop: reachable from both ends at u
                let frac = if w <= 0.0 { 1.0 } else { ((2.0 * rem) / w).min(1.0) };
                total_length += edge_len * frac;
                continue;
            }

            if scratch.done[v] == run {
                // v was finalized earlier, so its side already contributed min(1, rem_v/w).
                // The correct joint total is min(1, (rem_u + rem_v)/w).
                let remv = cutoff - scratch.dt[v];
                let a = if w <= 0.0 { 1.0 } else { ( (rem + remv) / w ).min(1.0) };
                let b = if w <= 0.0 { 1.0 } else { ( remv / w ).min(1.0) };
                total_length += edge_len * (a - b);
                continue;
            }

            // v not yet finalized: credit the one-sided share reachable from u
            let one_sided = if w <= 0.0 { 1.0 } else { ( rem / w ).min(1.0) };
            total_length += edge_len * one_sided;

            let nt = t + w;
            if nt > cutoff {
                continue;
            }

            let cur = if scratch.stamp[v] == run { scratch.dt[v] } else { inf };
            if nt < cur {
                scratch.dt[v] = nt;
                scratch.stamp[v] = run;
                scratch.push_heap(nt, v);
            }
        }
    }

    total_length
}

/// Union-find algorithm to determine connected component IDs for each node.
fn find_components(n: usize, src: &[usize], dst: &[usize]) -> Vec<usize> {
    let mut parent: Vec<usize> = (0..n).collect();
    for (&x_orig, &y_orig) in src.iter().zip(dst.iter()) {
        let mut x = x_orig;
        while parent[x] != x {
            parent[x] = parent[parent[x]];
            x = parent[x];
        }
        let ra = x;

        let mut y = y_orig;
        while parent[y] != y {
            parent[y] = parent[parent[y]];
            y = parent[y];
        }
        let rb = y;

        if ra != rb {
            parent[ra] = rb;
        }
    }
    for i in 0..n {
        let mut x = i;
        while parent[x] != x {
            parent[x] = parent[parent[x]];
            x = parent[x];
        }
        parent[i] = x;
    }
    parent
}

/// Build Compressed Sparse Row (CSR) graph representation.
/// Drops self-loops, collapses parallel edges to minimum travel time,
/// and returns CSR structures along with connected component analysis.
///
/// @param n_nodes Number of nodes in the graph (0-indexed: 0..n-1).
/// @param u From-node vector (0-indexed).
/// @param v To-node vector (0-indexed).
/// @param wt Travel time in seconds for each edge.
/// @param wl Physical length in meters for each edge.
/// @return A named list containing CSR arrays and connected-component summaries.
/// @export
#[extendr]
fn rust_build_csr(
    n_nodes: i32,
    u: Vec<i32>,
    v: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    let m = u.len();
    if v.len() != m || wt.len() != m || wl.len() != m {
        throw_r_error("u, v, wt, and wl must have the same length.");
    }

    // Map undirected node pairs (min, max) to best (travel_time, length)
    let mut best_edges: HashMap<(usize, usize), (f64, f64)> = HashMap::with_capacity(m);

    for i in 0..m {
        if u[i] < 0 || v[i] < 0 {
            continue;
        }
        let a = u[i] as usize;
        let b = v[i] as usize;
        if a == b || a >= n || b >= n {
            continue; // drop self-loops or out-of-bounds
        }
        let t = wt[i];
        let l = wl[i];
        if !t.is_finite() || t < 0.0 || !l.is_finite() || l < 0.0 {
            continue;
        }
        let key = if a <= b { (a, b) } else { (b, a) };

        best_edges
            .entry(key)
            .and_modify(|existing| {
                if t < existing.0 {
                    *existing = (t, l);
                }
            })
            .or_insert((t, l));
    }

    let mut src: Vec<usize> = Vec::with_capacity(best_edges.len());
    let mut dst: Vec<usize> = Vec::with_capacity(best_edges.len());
    let mut wtime: Vec<f64> = Vec::with_capacity(best_edges.len());
    let mut wlen: Vec<f64> = Vec::with_capacity(best_edges.len());

    for (&(a, b), &(t, l)) in &best_edges {
        src.push(a);
        dst.push(b);
        wtime.push(t);
        wlen.push(l);
    }

    let e = src.len();
    let mut deg = vec![0usize; n];
    for i in 0..e {
        deg[src[i]] += 1;
        deg[dst[i]] += 1;
    }

    let mut head = vec![0usize; n + 1];
    for i in 0..n {
        head[i + 1] = head[i] + deg[i];
    }

    let mut pos = head[..n].to_vec();
    let mut to = vec![0usize; 2 * e];
    let mut wtarr = vec![0.0f64; 2 * e];
    let mut wlarr = vec![0.0f64; 2 * e];

    for i in 0..e {
        let a = src[i];
        let b = dst[i];
        let t = wtime[i];
        let l = wlen[i];

        let pa = pos[a];
        to[pa] = b;
        wtarr[pa] = t;
        wlarr[pa] = l;
        pos[a] += 1;

        let pb = pos[b];
        to[pb] = a;
        wtarr[pb] = t;
        wlarr[pb] = l;
        pos[b] += 1;
    }

    let comp = find_components(n, &src, &dst);

    // Count component sizes to identify giant connected component
    let mut comp_counts: HashMap<usize, usize> = HashMap::new();
    for &c in &comp {
        *comp_counts.entry(c).or_insert(0) += 1;
    }

    let mut giant_id = 0usize;
    let mut giant_size = 0usize;
    for (&cid, &count) in &comp_counts {
        if count > giant_size {
            giant_size = count;
            giant_id = cid;
        }
    }

    list!(
        head = head.into_iter().map(|x| x as f64).collect::<Vec<f64>>(),
        to = to.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        wt = wtarr,
        wl = wlarr,
        comp = comp.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        n_edges_collapsed = e as i32,
        giant_comp_id = giant_id as i32,
        giant_comp_size = giant_size as i32,
        total_components = comp_counts.len() as i32
    )
}

/// Compute reachable walkable network length in parallel for a set of target nodes.
///
/// @param n_nodes Total number of nodes in graph.
/// @param head_num CSR head array.
/// @param to CSR destination nodes.
/// @param wt CSR travel times (seconds).
/// @param wl CSR lengths (meters).
/// @param target_nodes Indices of nodes to compute metric for (0-indexed).
/// @param cutoff Walk travel-time budget (seconds, default 600.0 = 10 min).
/// @param num_threads Number of worker threads (limited to 1 or 2).
/// @return A numeric vector of reachable street lengths in meters, one per target node.
/// @export
#[extendr]
fn rust_compute_reachable_length(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
    target_nodes: Vec<i32>,
    cutoff: f64,
    num_threads: i32,
) -> Vec<f64> {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() || wl.len() != to_u.len() {
        throw_r_error("CSR wt and wl lengths must match 'to' length.");
    }

    let targets: Vec<usize> = target_nodes
        .into_iter()
        .map(|x| if x < 0 { usize::MAX } else { x as usize })
        .collect();

    let compute_fn = || {
        targets
            .par_iter()
            .map_init(
                || DijkstraScratch::new(n),
                |scratch, &src| {
                    if src >= n {
                        f64::NAN
                    } else {
                        dijkstra_reachable_length_single(
                            src, &head, &to_u, &wt, &wl, cutoff, scratch,
                        )
                    }
                },
            )
            .collect::<Vec<f64>>()
    };

    let thread_count = num_threads.clamp(1, 64) as usize;
    let pool = rayon::ThreadPoolBuilder::new()
        .num_threads(thread_count)
        .build();
    match pool {
        Ok(p) => p.install(compute_fn),
        Err(_) => compute_fn(),
    }
}

/// Compute detour ratio (circuity) for sampled origin-destination pairs.
///
/// Circuity is defined as actual network shortest path distance divided by
/// Euclidean straight-line distance. Values close to 1.0 indicate highly direct
/// routes; higher values indicate circuitous paths and poor permeability.
///
/// @param n_nodes Total number of nodes.
/// @param head_num CSR head array.
/// @param to CSR destination array.
/// @param wt CSR travel time array.
/// @param wl CSR length array.
/// @param coords_x Vector of node X coordinates (meters).
/// @param coords_y Vector of node Y coordinates (meters).
/// @param sample_nodes Nodes from which to measure circuity.
/// @param cutoff Travel time cutoff in seconds.
/// @return A named list of sampled node IDs, mean and maximum circuity, and destination counts.
/// @export
#[extendr]
fn rust_compute_circuity_sample(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
    coords_x: Vec<f64>,
    coords_y: Vec<f64>,
    sample_nodes: Vec<i32>,
    cutoff: f64,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    if coords_x.len() != n || coords_y.len() != n {
        throw_r_error("coords_x and coords_y lengths must equal n_nodes.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() || wl.len() != to_u.len() {
        throw_r_error("CSR wt and wl lengths must match 'to' length.");
    }
    let samples: Vec<usize> = sample_nodes
        .iter()
        .map(|&x| if x < 0 { usize::MAX } else { x as usize })
        .collect();

    let mut mean_circuities: Vec<f64> = Vec::with_capacity(samples.len());
    let mut max_circuities: Vec<f64> = Vec::with_capacity(samples.len());
    let mut reached_counts: Vec<i32> = Vec::with_capacity(samples.len());

    let mut scratch = DijkstraScratch::new(n);

    for &src in &samples {
        if src >= n {
            mean_circuities.push(f64::NAN);
            max_circuities.push(f64::NAN);
            reached_counts.push(0);
            continue;
        }

        scratch.next_run();
        let run = scratch.run;
        scratch.dt[src] = 0.0;
        scratch.dl[src] = 0.0;
        scratch.stamp[src] = run;
        scratch.ht.clear();
        scratch.hv.clear();
        scratch.push_heap(0.0, src);

        let inf = f64::INFINITY;
        let mut ratios: Vec<f64> = Vec::new();
        let sx = coords_x[src];
        let sy = coords_y[src];

        while !scratch.ht.is_empty() {
            let (t, u) = scratch.pop_heap();
            if scratch.done[u] == run {
                continue;
            }
            scratch.done[u] = run;

            if u != src {
                let dx = coords_x[u] - sx;
                let dy = coords_y[u] - sy;
                let euclid = (dx * dx + dy * dy).sqrt();
                let net_dist = scratch.dl[u];
                if euclid > 50.0 { // ignore very close neighbors to avoid division by zero
                    let ratio = net_dist / euclid;
                    if ratio >= 1.0 && ratio < 10.0 {
                        ratios.push(ratio);
                    }
                }
            }

            let start = head[u];
            let end = head[u + 1];
            let cur_len = scratch.dl[u];
            for i in start..end {
                let v = to_u[i];
                let w = wt[i];
                let l = wl[i];
                let nt = t + w;
                if nt > cutoff {
                    continue;
                }
                let cur = if scratch.stamp[v] == run { scratch.dt[v] } else { inf };
                if nt < cur {
                    scratch.dt[v] = nt;
                    scratch.dl[v] = cur_len + l;
                    scratch.stamp[v] = run;
                    scratch.push_heap(nt, v);
                }
            }
        }

        if ratios.is_empty() {
            mean_circuities.push(f64::NAN);
            max_circuities.push(f64::NAN);
            reached_counts.push(0);
        } else {
            let sum: f64 = ratios.iter().sum();
            let mean = sum / ratios.len() as f64;
            let max = ratios.iter().cloned().fold(f64::MIN, f64::max);
            mean_circuities.push(mean);
            max_circuities.push(max);
            reached_counts.push(ratios.len() as i32);
        }
    }

    list!(
        node_id = sample_nodes,
        mean_circuity = mean_circuities,
        max_circuity = max_circuities,
        destinations_reached = reached_counts
    )
}

/// Compute shortest path between source and target nodes using Dijkstra.
///
/// @param n_nodes Total number of nodes.
/// @param head_num CSR head array.
/// @param to CSR destination array.
/// @param wt CSR travel time array (seconds).
/// @param wl CSR length array (meters).
/// @param src_node Origin node (0-indexed).
/// @param dst_node Destination node (0-indexed).
/// @return A named list with path availability, node and edge IDs, travel time, and length.
/// @export
#[extendr]
fn rust_shortest_path(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
    src_node: i32,
    dst_node: i32,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() || wl.len() != to_u.len() {
        throw_r_error("CSR wt and wl lengths must match 'to' length.");
    }

    let src = if src_node < 0 { usize::MAX } else { src_node as usize };
    let dst = if dst_node < 0 { usize::MAX } else { dst_node as usize };

    if src >= n || dst >= n {
        return list!(
            found = false,
            node_path = Vec::<i32>::new(),
            edge_indices = Vec::<i32>::new(),
            total_time_s = f64::NAN,
            total_length_m = f64::NAN
        );
    }

    if src == dst {
        return list!(
            found = true,
            node_path = vec![src_node],
            edge_indices = Vec::<i32>::new(),
            total_time_s = 0.0,
            total_length_m = 0.0
        );
    }

    let mut dist = vec![f64::INFINITY; n];
    let mut dist_len = vec![0.0f64; n];
    let mut prev_node = vec![usize::MAX; n];
    let mut prev_edge = vec![usize::MAX; n];
    let mut done = vec![false; n];

    let mut ht: Vec<f64> = Vec::with_capacity(1024);
    let mut hv: Vec<usize> = Vec::with_capacity(1024);

    let push_heap = |ht: &mut Vec<f64>, hv: &mut Vec<usize>, time: f64, node: usize| {
        let mut j = ht.len();
        ht.push(time);
        hv.push(node);
        while j > 0 {
            let p = (j - 1) / 2;
            if ht[p] <= ht[j] {
                break;
            }
            ht.swap(p, j);
            hv.swap(p, j);
            j = p;
        }
    };

    let pop_heap = |ht: &mut Vec<f64>, hv: &mut Vec<usize>| -> (f64, usize) {
        let min_t = ht[0];
        let min_v = hv[0];
        let last_idx = ht.len() - 1;
        if last_idx > 0 {
            ht[0] = ht[last_idx];
            hv[0] = hv[last_idx];
            ht.truncate(last_idx);
            hv.truncate(last_idx);

            let size = ht.len();
            let mut i = 0;
            loop {
                let l = 2 * i + 1;
                let r = 2 * i + 2;
                let mut k = i;
                if l < size && ht[l] < ht[k] {
                    k = l;
                }
                if r < size && ht[r] < ht[k] {
                    k = r;
                }
                if k == i {
                    break;
                }
                ht.swap(i, k);
                hv.swap(i, k);
                i = k;
            }
        } else {
            ht.clear();
            hv.clear();
        }
        (min_t, min_v)
    };

    dist[src] = 0.0;
    push_heap(&mut ht, &mut hv, 0.0, src);

    let mut found = false;

    while !ht.is_empty() {
        let (t, u) = pop_heap(&mut ht, &mut hv);
        if done[u] {
            continue;
        }
        done[u] = true;

        if u == dst {
            found = true;
            break;
        }

        let start = head[u];
        let end = head[u + 1];

        for i in start..end {
            let v = to_u[i];
            let w = wt[i];
            let l = wl[i];

            if done[v] {
                continue;
            }

            let nt = t + w;
            if nt < dist[v] {
                dist[v] = nt;
                dist_len[v] = dist_len[u] + l;
                prev_node[v] = u;
                prev_edge[v] = i;
                push_heap(&mut ht, &mut hv, nt, v);
            }
        }
    }

    if !found {
        return list!(
            found = false,
            node_path = Vec::<i32>::new(),
            edge_indices = Vec::<i32>::new(),
            total_time_s = f64::NAN,
            total_length_m = f64::NAN
        );
    }

    // Trace path from dst back to src
    let mut node_path: Vec<i32> = Vec::new();
    let mut edge_indices: Vec<i32> = Vec::new();
    let mut curr = dst;
    while curr != src {
        node_path.push(curr as i32);
        edge_indices.push(prev_edge[curr] as i32);
        curr = prev_node[curr];
    }
    node_path.push(src as i32);
    node_path.reverse();
    edge_indices.reverse();

    list!(
        found = true,
        node_path = node_path,
        edge_indices = edge_indices,
        total_time_s = dist[dst],
        total_length_m = dist_len[dst]
    )
}

/// Extract reachable edges and nodes within cutoff time from an origin node.
///
/// @param n_nodes Total number of nodes.
/// @param head_num CSR head array.
/// @param to CSR destination array.
/// @param wt CSR travel time array (seconds).
/// @param wl CSR length array (meters).
/// @param src_node Origin node (0-indexed).
/// @param cutoff Travel time cutoff in seconds.
/// @return A named list of reachable nodes, times, and traversable edge portions.
/// @export
#[extendr]
fn rust_isochrone_subgraph(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
    src_node: i32,
    cutoff: f64,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() || wl.len() != to_u.len() {
        throw_r_error("CSR wt and wl lengths must match 'to' length.");
    }
    let src = if src_node < 0 { usize::MAX } else { src_node as usize };

    if src >= n {
        return list!(
            reached_nodes = Vec::<i32>::new(),
            node_times = Vec::<f64>::new(),
            edge_from = Vec::<i32>::new(),
            edge_to = Vec::<i32>::new(),
            edge_fraction = Vec::<f64>::new(),
            edge_length = Vec::<f64>::new(),
            edge_reached_length = Vec::<f64>::new()
        );
    }

    let mut dist = vec![f64::INFINITY; n];
    let mut done = vec![false; n];
    let mut ht: Vec<f64> = Vec::with_capacity(1024);
    let mut hv: Vec<usize> = Vec::with_capacity(1024);

    let push_heap = |ht: &mut Vec<f64>, hv: &mut Vec<usize>, time: f64, node: usize| {
        let mut j = ht.len();
        ht.push(time);
        hv.push(node);
        while j > 0 {
            let p = (j - 1) / 2;
            if ht[p] <= ht[j] {
                break;
            }
            ht.swap(p, j);
            hv.swap(p, j);
            j = p;
        }
    };

    let pop_heap = |ht: &mut Vec<f64>, hv: &mut Vec<usize>| -> (f64, usize) {
        let min_t = ht[0];
        let min_v = hv[0];
        let last_idx = ht.len() - 1;
        if last_idx > 0 {
            ht[0] = ht[last_idx];
            hv[0] = hv[last_idx];
            ht.truncate(last_idx);
            hv.truncate(last_idx);

            let size = ht.len();
            let mut i = 0;
            loop {
                let l = 2 * i + 1;
                let r = 2 * i + 2;
                let mut k = i;
                if l < size && ht[l] < ht[k] {
                    k = l;
                }
                if r < size && ht[r] < ht[k] {
                    k = r;
                }
                if k == i {
                    break;
                }
                ht.swap(i, k);
                hv.swap(i, k);
                i = k;
            }
        } else {
            ht.clear();
            hv.clear();
        }
        (min_t, min_v)
    };

    dist[src] = 0.0;
    push_heap(&mut ht, &mut hv, 0.0, src);

    while !ht.is_empty() {
        let (t, u) = pop_heap(&mut ht, &mut hv);
        if done[u] {
            continue;
        }
        done[u] = true;

        let start = head[u];
        let end = head[u + 1];

        for i in start..end {
            let v = to_u[i];
            let w = wt[i];

            let nt = t + w;
            if nt <= cutoff && nt < dist[v] {
                dist[v] = nt;
                push_heap(&mut ht, &mut hv, nt, v);
            }
        }
    }

    let mut reached_nodes: Vec<i32> = Vec::new();
    let mut node_times: Vec<f64> = Vec::new();
    for i in 0..n {
        if dist[i] <= cutoff {
            reached_nodes.push(i as i32);
            node_times.push(dist[i]);
        }
    }

    // Collect edges with partial or full reach (undirected: only a <= b)
    let mut edge_from: Vec<i32> = Vec::new();
    let mut edge_to: Vec<i32> = Vec::new();
    let mut edge_fraction: Vec<f64> = Vec::new();
    let mut edge_length: Vec<f64> = Vec::new();
    let mut edge_reached_length: Vec<f64> = Vec::new();

    for u in 0..n {
        let t_u = dist[u];
        let rem_u = (cutoff - t_u).max(0.0);

        let start = head[u];
        let end = head[u + 1];
        for i in start..end {
            let v = to_u[i];
            if u <= v {
                let t_v = dist[v];
                let rem_v = (cutoff - t_v).max(0.0);
                let w = wt[i];
                let l = wl[i];

                let frac = if w <= 0.0 {
                    if t_u <= cutoff || t_v <= cutoff { 1.0 } else { 0.0 }
                } else {
                    let fu = if t_u <= cutoff { rem_u / w } else { 0.0 };
                    let fv = if t_v <= cutoff { rem_v / w } else { 0.0 };
                    (fu + fv).min(1.0)
                };

                if frac > 0.0 {
                    edge_from.push(u as i32);
                    edge_to.push(v as i32);
                    edge_fraction.push(frac);
                    edge_length.push(l);
                    edge_reached_length.push(l * frac);
                }
            }
        }
    }

    list!(
        reached_nodes = reached_nodes,
        node_times = node_times,
        edge_from = edge_from,
        edge_to = edge_to,
        edge_fraction = edge_fraction,
        edge_length = edge_length,
        edge_reached_length = edge_reached_length
    )
}

/// Compute cumulative POI accessibility for target nodes in parallel.
///
/// @param n_nodes Total number of nodes.
/// @param head_num CSR head array.
/// @param to CSR destination array.
/// @param wt CSR travel time array (seconds).
/// @param target_nodes Indices of nodes to compute accessibility for (0-indexed).
/// @param poi_nodes Vector of node indices where POIs are situated.
/// @param poi_weights Vector of weights/counts for each POI node.
/// @param cutoff Travel time cutoff in seconds.
/// @param num_threads Number of worker threads (limited to 1 or 2).
/// @return A named list of reachable POI counts and nearest POI times per target node.
/// @export
#[extendr]
fn rust_compute_access_multi(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    target_nodes: Vec<i32>,
    poi_nodes: Vec<i32>,
    poi_weights: Vec<f64>,
    cutoff: f64,
    num_threads: i32,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() {
        throw_r_error("CSR wt length must match 'to' length.");
    }
    let targets: Vec<usize> = target_nodes
        .into_iter()
        .map(|x| if x < 0 { usize::MAX } else { x as usize })
        .collect();

    // Build dense POI weight map
    let mut poi_map = vec![0.0f64; n];
    for (&node_idx, &weight) in poi_nodes.iter().zip(poi_weights.iter()) {
        if node_idx < 0 || !weight.is_finite() || weight <= 0.0 {
            continue;
        }
        let u = node_idx as usize;
        if u < n {
            poi_map[u] += weight;
        }
    }

    let compute_fn = || {
        targets
            .par_iter()
            .map_init(
                || DijkstraScratch::new(n),
                |scratch, &src| {
                    if src >= n {
                        return (f64::NAN, f64::NAN);
                    }
                    scratch.next_run();
                    let run = scratch.run;

                    scratch.dt[src] = 0.0;
                    scratch.stamp[src] = run;
                    scratch.ht.clear();
                    scratch.hv.clear();
                    scratch.push_heap(0.0, src);

                    let inf = f64::INFINITY;
                    let mut cum_weight = 0.0f64;
                    let mut min_time_s = f64::NAN;

                    while !scratch.ht.is_empty() {
                        let (t, u) = scratch.pop_heap();
                        if scratch.done[u] == run {
                            continue;
                        }
                        scratch.done[u] = run;

                        let w_poi = poi_map[u];
                        if w_poi > 0.0 {
                            cum_weight += w_poi;
                            if min_time_s.is_nan() {
                                min_time_s = t;
                            }
                        }

                        let start = head[u];
                        let end = head[u + 1];

                        for i in start..end {
                            let v = to_u[i];
                            let w = wt[i];
                            let nt = t + w;
                            if nt > cutoff {
                                continue;
                            }
                            let cur = if scratch.stamp[v] == run { scratch.dt[v] } else { inf };
                            if nt < cur {
                                scratch.dt[v] = nt;
                                scratch.stamp[v] = run;
                                scratch.push_heap(nt, v);
                            }
                        }
                    }

                    (cum_weight, min_time_s)
                },
            )
            .collect::<Vec<(f64, f64)>>()
    };

    let thread_count = num_threads.clamp(1, 64) as usize;
    let pool = rayon::ThreadPoolBuilder::new()
        .num_threads(thread_count)
        .build();
    let results = match pool {
        Ok(p) => p.install(compute_fn),
        Err(_) => compute_fn(),
    };

    let mut counts = Vec::with_capacity(results.len());
    let mut min_times = Vec::with_capacity(results.len());
    for (cnt, tm) in results {
        counts.push(cnt);
        min_times.push(tm);
    }

    list!(
        accessible_count = counts,
        min_time_s = min_times
    )
}

/// Compute POI accessibility with distance-decay weighting and k-nearest mean travel time.
///
/// @param n_nodes Total number of nodes.
/// @param head_num CSR head array.
/// @param to CSR destination array.
/// @param wt CSR travel time array (seconds).
/// @param target_nodes Indices of nodes to compute accessibility for (0-indexed).
/// @param poi_nodes Vector of node indices where POIs are situated.
/// @param poi_weights Vector of weights for each POI.
/// @param cutoff Travel time cutoff in seconds.
/// @param decay_type Integer code: 0 = none, 1 = exponential, 2 = gaussian, 3 = linear, 4 = power.
/// @param decay_param Decay parameter (beta for exp/power, sigma_s for gaussian).
/// @param k_nearest Number of nearest POIs for mean travel time calculation (>= 1).
/// @param num_threads Number of worker threads (>= 1).
/// @return A named list of decay-weighted `accessible_score`, `min_time_s`, and `k_nearest_time_s`.
/// @export
#[extendr]
fn rust_compute_access_decay(
    n_nodes: i32,
    head_num: Vec<f64>,
    to: Vec<i32>,
    wt: Vec<f64>,
    target_nodes: Vec<i32>,
    poi_nodes: Vec<i32>,
    poi_weights: Vec<f64>,
    cutoff: f64,
    decay_type: i32,
    decay_param: f64,
    k_nearest: i32,
    num_threads: i32,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    if head_num.len() != n + 1 {
        throw_r_error("head_num length must equal n_nodes + 1.");
    }
    let head: Vec<usize> = head_num.into_iter().map(|x| x.max(0.0) as usize).collect();
    let to_u: Vec<usize> = to
        .into_iter()
        .map(|x| {
            if x < 0 || (x as usize) >= n {
                throw_r_error("CSR 'to' index out of bounds.");
            }
            x as usize
        })
        .collect();
    if wt.len() != to_u.len() {
        throw_r_error("CSR wt length must match 'to' length.");
    }
    let targets: Vec<usize> = target_nodes
        .into_iter()
        .map(|x| if x < 0 { usize::MAX } else { x as usize })
        .collect();

    let mut poi_weight_map = vec![0.0f64; n];
    let mut poi_count_map = vec![0usize; n];
    for (&node_idx, &weight) in poi_nodes.iter().zip(poi_weights.iter()) {
        if node_idx < 0 || !weight.is_finite() || weight <= 0.0 {
            continue;
        }
        let u = node_idx as usize;
        if u < n {
            poi_weight_map[u] += weight;
            poi_count_map[u] += 1;
        }
    }

    let k_req = k_nearest.max(1) as usize;
    let safe_param = if decay_param.is_finite() && decay_param > 0.0 {
        decay_param
    } else {
        1.0
    };
    let safe_cutoff = if cutoff.is_finite() && cutoff > 0.0 {
        cutoff
    } else {
        600.0
    };

    let decay_factor = |t: f64| -> f64 {
        match decay_type {
            1 => (-safe_param * (t / 60.0)).exp(), // exponential: exp(-beta * t_min)
            2 => (-0.5 * (t / safe_param).powi(2)).exp(), // gaussian: exp(-0.5 * (t / sigma_s)^2)
            3 => (1.0 - t / safe_cutoff).max(0.0), // linear
            4 => (1.0 + t / 60.0).powf(-safe_param), // power/Hansen: (1 + t_min)^(-beta)
            _ => 1.0,                              // none
        }
    };

    let compute_fn = || {
        targets
            .par_iter()
            .map_init(
                || DijkstraScratch::new(n),
                |scratch, &src| {
                    if src >= n {
                        return (f64::NAN, f64::NAN, f64::NAN);
                    }
                    scratch.next_run();
                    let run = scratch.run;

                    scratch.dt[src] = 0.0;
                    scratch.stamp[src] = run;
                    scratch.ht.clear();
                    scratch.hv.clear();
                    scratch.push_heap(0.0, src);

                    let inf = f64::INFINITY;
                    let mut cum_score = 0.0f64;
                    let mut min_time_s = f64::NAN;
                    let mut k_sum = 0.0f64;
                    let mut k_seen = 0usize;

                    while !scratch.ht.is_empty() {
                        let (t, u) = scratch.pop_heap();
                        if scratch.done[u] == run {
                            continue;
                        }
                        scratch.done[u] = run;

                        let w_poi = poi_weight_map[u];
                        if w_poi > 0.0 {
                            cum_score += w_poi * decay_factor(t);
                            if min_time_s.is_nan() {
                                min_time_s = t;
                            }
                            let cnt = poi_count_map[u];
                            if k_seen < k_req && cnt > 0 {
                                let take = (k_req - k_seen).min(cnt);
                                k_sum += t * (take as f64);
                                k_seen += take;
                            }
                        }

                        let start = head[u];
                        let end = head[u + 1];

                        for i in start..end {
                            let v = to_u[i];
                            let w = wt[i];
                            let nt = t + w;
                            if nt > safe_cutoff {
                                continue;
                            }
                            let cur = if scratch.stamp[v] == run { scratch.dt[v] } else { inf };
                            if nt < cur {
                                scratch.dt[v] = nt;
                                scratch.stamp[v] = run;
                                scratch.push_heap(nt, v);
                            }
                        }
                    }

                    let k_mean_s = if k_seen > 0 {
                        k_sum / (k_seen as f64)
                    } else {
                        f64::NAN
                    };

                    (cum_score, min_time_s, k_mean_s)
                },
            )
            .collect::<Vec<(f64, f64, f64)>>()
    };

    let thread_count = num_threads.clamp(1, 64) as usize;
    let pool = rayon::ThreadPoolBuilder::new()
        .num_threads(thread_count)
        .build();
    let results = match pool {
        Ok(p) => p.install(compute_fn),
        Err(_) => compute_fn(),
    };

    let mut scores = Vec::with_capacity(results.len());
    let mut min_times = Vec::with_capacity(results.len());
    let mut k_times = Vec::with_capacity(results.len());
    for (sc, tm, kt) in results {
        scores.push(sc);
        min_times.push(tm);
        k_times.push(kt);
    }

    list!(
        accessible_score = scores,
        min_time_s = min_times,
        k_nearest_time_s = k_times
    )
}

/// Build Compressed Sparse Row (CSR) multigraph representation.
/// Preserves parallel edges and self-loops so reachable network length
/// accounts for all physical street segments (e.g. dual carriageways, loops).
///
/// @param n_nodes Number of nodes in the graph (0-indexed: 0..n-1).
/// @param u From-node vector (0-indexed).
/// @param v To-node vector (0-indexed).
/// @param wt Travel time in seconds for each edge.
/// @param wl Physical length in meters for each edge.
/// @return A named list containing CSR arrays and connected-component summaries.
/// @export
#[extendr]
fn rust_build_csr_multigraph(
    n_nodes: i32,
    u: Vec<i32>,
    v: Vec<i32>,
    wt: Vec<f64>,
    wl: Vec<f64>,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    let m = u.len();
    if v.len() != m || wt.len() != m || wl.len() != m {
        throw_r_error("u, v, wt, and wl must have the same length.");
    }

    let mut src: Vec<usize> = Vec::with_capacity(m);
    let mut dst: Vec<usize> = Vec::with_capacity(m);
    let mut wtime: Vec<f64> = Vec::with_capacity(m);
    let mut wlen: Vec<f64> = Vec::with_capacity(m);

    for i in 0..m {
        if u[i] < 0 || v[i] < 0 {
            continue;
        }
        let a = u[i] as usize;
        let b = v[i] as usize;
        if a >= n || b >= n {
            continue;
        }
        let t = wt[i];
        let l = wl[i];
        if !t.is_finite() || t < 0.0 || !l.is_finite() || l < 0.0 {
            continue;
        }
        src.push(a);
        dst.push(b);
        wtime.push(t);
        wlen.push(l);
    }

    let e = src.len();
    let mut deg = vec![0usize; n];
    let mut total_slots = 0usize;
    for i in 0..e {
        if src[i] == dst[i] {
            deg[src[i]] += 1;
            total_slots += 1;
        } else {
            deg[src[i]] += 1;
            deg[dst[i]] += 1;
            total_slots += 2;
        }
    }

    let mut head = vec![0usize; n + 1];
    for i in 0..n {
        head[i + 1] = head[i] + deg[i];
    }

    let mut pos = head[..n].to_vec();
    let mut to = vec![0usize; total_slots];
    let mut wtarr = vec![0.0f64; total_slots];
    let mut wlarr = vec![0.0f64; total_slots];

    for i in 0..e {
        let a = src[i];
        let b = dst[i];
        let t = wtime[i];
        let l = wlen[i];

        let pa = pos[a];
        to[pa] = b;
        wtarr[pa] = t;
        wlarr[pa] = l;
        pos[a] += 1;

        if a != b {
            let pb = pos[b];
            to[pb] = a;
            wtarr[pb] = t;
            wlarr[pb] = l;
            pos[b] += 1;
        }
    }

    let comp = find_components(n, &src, &dst);
    let mut comp_counts: HashMap<usize, usize> = HashMap::new();
    for &c in &comp {
        *comp_counts.entry(c).or_insert(0) += 1;
    }

    let mut giant_id = 0usize;
    let mut giant_size = 0usize;
    for (&cid, &count) in &comp_counts {
        if count > giant_size {
            giant_size = count;
            giant_id = cid;
        }
    }

    list!(
        head = head.into_iter().map(|x| x as f64).collect::<Vec<f64>>(),
        to = to.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        wt = wtarr,
        wl = wlarr,
        comp = comp.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        n_edges_total = e as i32,
        giant_comp_id = giant_id as i32,
        giant_comp_size = giant_size as i32,
        total_components = comp_counts.len() as i32
    )
}

/// Build directed Compressed Sparse Row (CSR) graph representation.
/// Stores asymmetric travel times (`wt_uv` for u->v, `wt_vu` for v->u)
/// to support slope-dependent walking speeds (e.g., Tobler/Higgins).
///
/// @param n_nodes Number of nodes in the graph (0-indexed: 0..n-1).
/// @param u From-node vector (0-indexed).
/// @param v To-node vector (0-indexed).
/// @param wt_uv Travel time in seconds from u to v.
/// @param wt_vu Travel time in seconds from v to u.
/// @param wl Physical length in meters for each edge.
/// @return A named list containing directed CSR arrays and connected-component summaries.
/// @export
#[extendr]
fn rust_build_directed_csr(
    n_nodes: i32,
    u: Vec<i32>,
    v: Vec<i32>,
    wt_uv: Vec<f64>,
    wt_vu: Vec<f64>,
    wl: Vec<f64>,
) -> List {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    let m = u.len();
    if v.len() != m || wt_uv.len() != m || wt_vu.len() != m || wl.len() != m {
        throw_r_error("u, v, wt_uv, wt_vu, and wl must have the same length.");
    }

    let mut src: Vec<usize> = Vec::with_capacity(m);
    let mut dst: Vec<usize> = Vec::with_capacity(m);
    let mut tuv: Vec<f64> = Vec::with_capacity(m);
    let mut tvu: Vec<f64> = Vec::with_capacity(m);
    let mut wlen: Vec<f64> = Vec::with_capacity(m);

    for i in 0..m {
        if u[i] < 0 || v[i] < 0 {
            continue;
        }
        let a = u[i] as usize;
        let b = v[i] as usize;
        if a >= n || b >= n {
            continue;
        }
        let t1 = wt_uv[i];
        let t2 = wt_vu[i];
        let l = wl[i];
        if !t1.is_finite() || t1 < 0.0 || !t2.is_finite() || t2 < 0.0 || !l.is_finite() || l < 0.0 {
            continue;
        }
        src.push(a);
        dst.push(b);
        tuv.push(t1);
        tvu.push(t2);
        wlen.push(l);
    }

    let e = src.len();
    let mut deg = vec![0usize; n];
    let mut total_slots = 0usize;
    for i in 0..e {
        if src[i] == dst[i] {
            deg[src[i]] += 1;
            total_slots += 1;
        } else {
            deg[src[i]] += 1;
            deg[dst[i]] += 1;
            total_slots += 2;
        }
    }

    let mut head = vec![0usize; n + 1];
    for i in 0..n {
        head[i + 1] = head[i] + deg[i];
    }

    let mut pos = head[..n].to_vec();
    let mut to = vec![0usize; total_slots];
    let mut wtarr = vec![0.0f64; total_slots];
    let mut wlarr = vec![0.0f64; total_slots];

    for i in 0..e {
        let a = src[i];
        let b = dst[i];
        let l = wlen[i];

        let pa = pos[a];
        to[pa] = b;
        wtarr[pa] = tuv[i];
        wlarr[pa] = l;
        pos[a] += 1;

        if a != b {
            let pb = pos[b];
            to[pb] = a;
            wtarr[pb] = tvu[i];
            wlarr[pb] = l;
            pos[b] += 1;
        }
    }

    let comp = find_components(n, &src, &dst);
    let mut comp_counts: HashMap<usize, usize> = HashMap::new();
    for &c in &comp {
        *comp_counts.entry(c).or_insert(0) += 1;
    }

    let mut giant_id = 0usize;
    let mut giant_size = 0usize;
    for (&cid, &count) in &comp_counts {
        if count > giant_size {
            giant_size = count;
            giant_id = cid;
        }
    }

    list!(
        head = head.into_iter().map(|x| x as f64).collect::<Vec<f64>>(),
        to = to.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        wt = wtarr,
        wl = wlarr,
        comp = comp.into_iter().map(|x| x as i32).collect::<Vec<i32>>(),
        n_edges_total = e as i32,
        giant_comp_id = giant_id as i32,
        giant_comp_size = giant_size as i32,
        total_components = comp_counts.len() as i32
    )
}

/// Compute exact or radius-bounded weighted edge betweenness centrality in parallel (Brandes).
///
/// @param n_nodes Number of nodes in the graph (0-indexed: 0..n-1).
/// @param u From-node vector (0-indexed, length m).
/// @param v To-node vector (0-indexed, length m).
/// @param wt Edge impedance/length vector (positive, length m).
/// @param directed Logical; if FALSE, treats each edge as bidirectional and divides undirected pair counts by 2.
/// @param cutoff Maximum path weight cutoff (`<= 0` for unbounded global betweenness).
/// @param origin_weights Node origin weights (length n_nodes).
/// @param dest_weights Node destination weights (length n_nodes).
/// @param num_threads Number of Rayon worker threads (>= 1).
/// @return Numeric vector of length `m` giving edge betweenness for each input edge.
/// @export
#[extendr]
fn rust_edge_betweenness(
    n_nodes: i32,
    u: Vec<i32>,
    v: Vec<i32>,
    wt: Vec<f64>,
    directed: bool,
    cutoff: f64,
    origin_weights: Vec<f64>,
    dest_weights: Vec<f64>,
    num_threads: i32,
) -> Vec<f64> {
    let n = if n_nodes < 0 {
        throw_r_error("n_nodes must be non-negative.");
    } else {
        n_nodes as usize
    };
    let m = u.len();
    if v.len() != m || wt.len() != m {
        throw_r_error("u, v, and wt must have the same length.");
    }
    if origin_weights.len() != n || dest_weights.len() != n {
        throw_r_error("origin_weights and dest_weights lengths must equal n_nodes.");
    }
    if n == 0 || m == 0 {
        return vec![0.0; m];
    }

    // Build adjacency CSR carrying original edge_idx (0..m-1)
    let mut deg = vec![0usize; n];
    let mut total_slots = 0usize;
    for i in 0..m {
        if u[i] < 0 || v[i] < 0 {
            continue;
        }
        let a = u[i] as usize;
        let b = v[i] as usize;
        let w = wt[i];
        if a >= n || b >= n || a == b || !w.is_finite() || w <= 0.0 {
            continue;
        }
        deg[a] += 1;
        total_slots += 1;
        if !directed {
            deg[b] += 1;
            total_slots += 1;
        }
    }

    let mut head = vec![0usize; n + 1];
    for i in 0..n {
        head[i + 1] = head[i] + deg[i];
    }
    let mut pos = head[..n].to_vec();
    let mut to = vec![0usize; total_slots];
    let mut w_arr = vec![0.0f64; total_slots];
    let mut e_idx = vec![0usize; total_slots];

    for i in 0..m {
        if u[i] < 0 || v[i] < 0 {
            continue;
        }
        let a = u[i] as usize;
        let b = v[i] as usize;
        let w = wt[i];
        if a >= n || b >= n || a == b || !w.is_finite() || w <= 0.0 {
            continue;
        }
        let pa = pos[a];
        to[pa] = b;
        w_arr[pa] = w;
        e_idx[pa] = i;
        pos[a] += 1;

        if !directed {
            let pb = pos[b];
            to[pb] = a;
            w_arr[pb] = w;
            e_idx[pb] = i;
            pos[b] += 1;
        }
    }

    let use_cutoff = cutoff.is_finite() && cutoff > 0.0;
    let sources: Vec<usize> = (0..n)
        .filter(|&s| origin_weights[s].is_finite() && origin_weights[s] > 0.0 && head[s] < head[s + 1])
        .collect();

    struct BrandesScratch {
        dist: Vec<f64>,
        sigma: Vec<f64>,
        delta: Vec<f64>,
        done: Vec<u32>,
        stamp: Vec<u32>,
        run: u32,
        preds: Vec<Vec<(usize, usize)>>,
        stack: Vec<usize>,
        ht: Vec<f64>,
        hv: Vec<usize>,
        local_eb: Vec<f64>,
    }

    impl BrandesScratch {
        fn new(n: usize, m: usize) -> Self {
            Self {
                dist: vec![0.0; n],
                sigma: vec![0.0; n],
                delta: vec![0.0; n],
                done: vec![0; n],
                stamp: vec![0; n],
                run: 1,
                preds: vec![Vec::new(); n],
                stack: Vec::with_capacity(n),
                ht: Vec::with_capacity(1024),
                hv: Vec::with_capacity(1024),
                local_eb: vec![0.0; m],
            }
        }

        #[inline(always)]
        fn next_run(&mut self) {
            if self.run == u32::MAX {
                self.done.fill(0);
                self.stamp.fill(0);
                self.run = 1;
            } else {
                self.run += 1;
            }
        }

        #[inline(always)]
        fn push_heap(&mut self, d: f64, node: usize) {
            let mut j = self.ht.len();
            self.ht.push(d);
            self.hv.push(node);
            while j > 0 {
                let p = (j - 1) / 2;
                if self.ht[p] <= self.ht[j] {
                    break;
                }
                self.ht.swap(p, j);
                self.hv.swap(p, j);
                j = p;
            }
        }

        #[inline(always)]
        fn pop_heap(&mut self) -> (f64, usize) {
            let min_d = self.ht[0];
            let min_v = self.hv[0];
            let last = self.ht.len() - 1;
            if last > 0 {
                self.ht[0] = self.ht[last];
                self.hv[0] = self.hv[last];
                self.ht.truncate(last);
                self.hv.truncate(last);
                let size = self.ht.len();
                let mut i = 0;
                loop {
                    let l = 2 * i + 1;
                    let r = 2 * i + 2;
                    let mut k = i;
                    if l < size && self.ht[l] < self.ht[k] {
                        k = l;
                    }
                    if r < size && self.ht[r] < self.ht[k] {
                        k = r;
                    }
                    if k == i {
                        break;
                    }
                    self.ht.swap(i, k);
                    self.hv.swap(i, k);
                    i = k;
                }
            } else {
                self.ht.clear();
                self.hv.clear();
            }
            (min_d, min_v)
        }
    }

    let compute_fn = || {
        sources
            .par_iter()
            .fold(
                || BrandesScratch::new(n, m),
                |mut sc, &s| {
                    let w_orig = origin_weights[s];
                    sc.next_run();
                    let run = sc.run;

                    sc.dist[s] = 0.0;
                    sc.sigma[s] = 1.0;
                    sc.delta[s] = 0.0;
                    sc.stamp[s] = run;
                    sc.preds[s].clear();
                    sc.stack.clear();
                    sc.ht.clear();
                    sc.hv.clear();
                    sc.push_heap(0.0, s);

                    while !sc.ht.is_empty() {
                        let (d_u, curr) = sc.pop_heap();
                        if sc.done[curr] == run {
                            continue;
                        }
                        sc.done[curr] = run;
                        sc.stack.push(curr);

                        let sig_u = sc.sigma[curr];
                        let start = head[curr];
                        let end = head[curr + 1];
                        for idx in start..end {
                            let nb = to[idx];
                            let w = w_arr[idx];
                            let nd = d_u + w;
                            if use_cutoff && nd > cutoff {
                                continue;
                            }
                            let tol = 1e-10 * (1.0 + nd);
                            if sc.stamp[nb] != run {
                                sc.stamp[nb] = run;
                                sc.dist[nb] = nd;
                                sc.sigma[nb] = sig_u;
                                sc.delta[nb] = 0.0;
                                sc.preds[nb].clear();
                                sc.preds[nb].push((curr, e_idx[idx]));
                                sc.push_heap(nd, nb);
                            } else if nd < sc.dist[nb] - tol {
                                sc.dist[nb] = nd;
                                sc.sigma[nb] = sig_u;
                                sc.preds[nb].clear();
                                sc.preds[nb].push((curr, e_idx[idx]));
                                sc.push_heap(nd, nb);
                            } else if (nd - sc.dist[nb]).abs() <= tol {
                                sc.sigma[nb] += sig_u;
                                sc.preds[nb].push((curr, e_idx[idx]));
                            }
                        }
                    }

                    while let Some(w_node) = sc.stack.pop() {
                        if w_node == s {
                            continue;
                        }
                        let sig_w = sc.sigma[w_node];
                        if sig_w <= 0.0 {
                            continue;
                        }
                        let d_w = dest_weights[w_node];
                        let w_dest = if d_w.is_finite() && d_w > 0.0 { d_w } else { 0.0 };
                        let total_flow = w_dest + sc.delta[w_node];
                        if total_flow <= 0.0 {
                            continue;
                        }
                        for &(p_node, eid) in &sc.preds[w_node] {
                            let c = (sc.sigma[p_node] / sig_w) * total_flow;
                            sc.local_eb[eid] += w_orig * c;
                            sc.delta[p_node] += c;
                        }
                    }

                    sc
                },
            )
            .map(|sc| sc.local_eb)
            .reduce(
                || vec![0.0f64; m],
                |mut a, b| {
                    for i in 0..m {
                        a[i] += b[i];
                    }
                    a
                },
            )
    };

    let thread_count = num_threads.clamp(1, 64) as usize;
    let pool = rayon::ThreadPoolBuilder::new()
        .num_threads(thread_count)
        .build();
    let mut eb = match pool {
        Ok(p) => p.install(compute_fn),
        Err(_) => compute_fn(),
    };

    if !directed {
        for val in &mut eb {
            *val *= 0.5;
        }
    }

    eb
}

// Module definition
extendr_module! {
    mod walkability;
    fn rust_build_csr;
    fn rust_build_csr_multigraph;
    fn rust_build_directed_csr;
    fn rust_compute_reachable_length;
    fn rust_compute_circuity_sample;
    fn rust_shortest_path;
    fn rust_isochrone_subgraph;
    fn rust_compute_access_multi;
    fn rust_compute_access_decay;
    fn rust_edge_betweenness;
}
