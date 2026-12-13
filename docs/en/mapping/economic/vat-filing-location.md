## VAT filing venue: original filing vs. recovery

Sources: [VAT Law, arts. 29 and 38](https://fgk.chinatax.gov.cn/zcfgk/c100009/c5237365/content.html), and [implementing regulation, arts. 42, 46 and 54](https://fgk.chinatax.gov.cn/zcfgk/c100010/c5246349/content.html), versions effective January 1, 2026. [Lean](../../../../CnLaw/Semantics/Economic/Taxation/VatFilingLocation.lean).

- Item (1): ordinary fixed establishment and separate head-office/branch filing across county lines. Intra-province and inter-province aggregation require different approval levels. Confirmed absence of approval differs from unverified approval. Permission to aggregate is not an obligation and does not exclude branch prepayment under regulation art. 46.
- Item (2): a taxpayer without a fixed establishment originally files at the transaction location. If non-filing and the recovery scenario are established, recovery is by the competent tax authority at the taxpayer's establishment or residence. These are not interchangeable venues.
- Items (3)–(5): model the location rules for natural persons' real-estate, natural-resource and construction transactions; the customs-designated venue for goods imports; and transaction-location withholding when the withholding agent's relevant location is abroad.

`assess` does not map addresses to jurisdictions or infer taxable status, liability, or the identity of an office. Facts and the applicable rule version must be verified upstream; unresolved, mixed, multi-location and special-rule cases must not be forced into a single branch. This venue rule is distinct from the territorial nexus in Article 4.
