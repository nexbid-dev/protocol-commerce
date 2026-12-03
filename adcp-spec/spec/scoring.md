# AdCP Scoring Model

**Version:** 0.1.1 (draft)

## The Formula

AdCP uses a weighted composite score to rank sponsored products in auction results:

```
score = (W_bid × normalized_bid) + (W_relevance × similarity) + (W_quality × quality_signal)
```

### Weights

| Weight | Symbol | Range |
|--------|--------|-------|
| Bid weight | W_bid | 0.0 – 1.0 |
| Relevance weight | W_relevance | 0.0 – 1.0 |
| Quality weight | W_quality | 0.0 – 1.0 |

**Constraint:** `W_bid + W_relevance + W_quality = 1.0`

The weights are chosen by the server operator. This specification does not define default values and does not require operators to publish their weights. What it requires instead is that every individual decision can be verified (see [Verifiable decisions](#verifiable-decisions)). Implementations MAY add further components (for example a context component) as long as the weights stay non-negative and sum to 1.

### Component Definitions

#### Normalized Bid

```
normalized_bid = bid_cents / max_bid_in_auction
```

Range: 0.0 to 1.0. The highest bidder gets 1.0. Normalization ensures bid magnitude doesn't dominate the score.

If only one participant: `normalized_bid = 1.0`.

#### Similarity (Relevance)

```
similarity = semantic_match(query, product)
```

Range: 0.0 to 1.0. Measures how well the product matches the agent's query. Implementation-specific — the spec does not mandate a particular similarity algorithm.

**Reference implementation (Nexbid):** PostgreSQL trigram similarity (`pg_trgm`) across title, description, and brand fields. `similarity = GREATEST(sim(title, q), sim(desc, q), sim(brand, q))`.

Implementations MAY use embedding-based similarity, BM25, or other ranking approaches. The protocol requires that the method is documented.

#### Quality Signal

```
quality_signal = campaign_quality_score
```

Range: 0.0 to 1.0. A composite metric reflecting the advertiser's historical performance:

- Click-through rate
- Product data completeness (title, description, image, availability)
- Landing page quality
- Historical relevance scores

Quality scores are maintained by the server and disclosed to the advertiser upon request.

## Score Properties

### Deterministic

Given identical inputs (bid, query, product catalog, quality scores), the formula produces identical output. There is no randomization component.

### Configurable

Server operators MAY adjust the weights, for example to favour relevance on a publisher-focused deployment, and MAY change them over time. A change of weights MUST change the rule version recorded in each decision (see below), so that decisions made under different weights can be told apart.

### Verifiable decisions

Verifiability in AdCP does not rest on a published formula but on a record of every individual decision. For every auction that produces or withholds a sponsored result, the server MUST create a **decision record** containing at least:

1. a unique decision identifier and a timestamp,
2. the request context the decision was based on (query or page context, placement),
3. for every candidate: its identifier, its bid, its component values (normalized bid, similarity, quality signal and any further components) and its composite score,
4. the result of every eligibility check (gates such as brand safety, budget or publisher rules) per candidate,
5. the winner, or the reason that no candidate won,
6. a rule version identifying the scoring rule and weights in effect.

The record MUST be serialized canonically, hashed, and signed with an asymmetric signature (Ed25519 or stronger). The public key and its version MUST be published, for example under `/.well-known/`.

Every participant who holds a decision identifier MUST be able to retrieve the part of the record that concerns them and verify that it is unchanged since the decision (hash and signature) and which inputs their own candidate entered the auction with. A party entitled to the full record (the operator, the network that owns the placement, or an auditor it appoints) MUST additionally be able to verify that the winner had the highest composite score among the eligible candidates and that no candidate that failed an eligibility check won.

Views MAY be restricted per participant: an advertiser sees its own candidate and whether it won, not the bids or scores of competitors, because a competitor's score can reveal its price. The signature MUST cover the full record, so a restricted view can still be checked against it.

Operators MAY additionally publish their weights. They are not required to.

**Reference implementation (Nexbid):** every placement decision is stored as an Ed25519-signed record with key versioning and a verification endpoint per decision identifier.

## Organic vs. Sponsored

AdCP distinguishes between organic and sponsored results:

| Aspect | Organic | Sponsored |
|--------|---------|-----------|
| Ranking | Similarity only | Composite score (bid + similarity + quality) |
| Billing | None | Per-click or per-action (configurable) |
| Disclosure | None required | `sponsored: true` MUST be set |
| Position | Ranked by relevance | Merged with organic results by score |

Servers MUST NOT disguise sponsored results as organic. The `sponsored` field is a protocol-level requirement.

## Merge Strategy

When both organic and sponsored results are present, the server merges them by score. A sponsored result with `score = 0.82` ranks between organic results with `similarity = 0.85` and `similarity = 0.80`.

This ensures that highly relevant organic results are not displaced by low-relevance, high-bid sponsored results.

## Anti-Gaming

The quality signal component prevents pure bid-based ranking; servers SHOULD use a non-zero W_quality. A high bidder with poor quality scores will be outranked by a moderate bidder with good quality. This incentivizes advertisers to invest in product data quality, not just ad spend.
