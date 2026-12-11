-- Generated from corpus/manifest.json and corpus/edition_events.json.
import CnLaw.Kernel.Edition
import CnLaw.Generated.LegislationLaw2015
import CnLaw.Generated.LaborContractLaw2007

namespace CnLaw.Generated.EditionHistory
open CnLaw.Edition

def versions : List Version := [
  ⟨"annual_leave_measures", "annual_leave_measures", "bdc74b0217748d7210c6f760f387cc5649a0185a1f0b0b276373e3790e068805", 20080918, none⟩,
  ⟨"annual_leave_regulation", "annual_leave_regulation", "4cc0cfd3e36c8208337d08351c728eea9c614f0747173bede0f714fb0c5474e0", 20080101, none⟩,
  ⟨"bankruptcy_interp2", "bankruptcy_interp2", "6926b99a0a09c27bf3aa5f3271c9602a1e9fcedff53d61ff7c9b02bd264a0b23", 20210101, none⟩,
  ⟨"bankruptcy_pending_cases", "bankruptcy_pending_cases", "182da7523f5f69d0093002308d2dfc002185d92d6abaef13770adbaeef5e9de7", 20070601, none⟩,
  ⟨"beneficial_ownership_measures", "beneficial_ownership_measures", "38cc3aafbfa4605f6e1b92bf10385f4864b54e90ae259eca4cb19eccfe6fb425", 20241101, none⟩,
  ⟨"bride_price_rules", "bride_price_rules", "f36d2b6017fba3b17f2946870a7e9348947f01425528120204aa45bb61590067", 20240201, none⟩,
  ⟨"civil_code_contract_general_interp", "civil_code_contract_general_interp", "9a15da3cb76ee45cdd967d18c28cf3222a7fec0cf07752fb5486e3a29249e7d8", 20231205, none⟩,
  ⟨"civil_code_contracts", "civil_code_contracts", "364c933616570b699df229b796c8f6aa85d89587c9963d4c97fba6b80aa97363", 20210101, none⟩,
  ⟨"civil_code_family", "civil_code_family", "ad1407cfa0907d6dce6ffe3e2b5d56a5bcfdd6f73c8c6b6dd9e911c3682e378c", 20210101, none⟩,
  ⟨"civil_code_family_interp1", "civil_code_family_interp1", "67b26e604c43fcf36a15739fb40d29ee7340f456817565cf3f43d6305f93c5db", 20210101, none⟩,
  ⟨"civil_code_family_interp2", "civil_code_family_interp2", "12fa644ab4c6b56bd2850893d5756a45118137eedd1c23eb395fee8141a33d78", 20250201, none⟩,
  ⟨"civil_code_general", "civil_code_general", "cac5646a80920e966b2ed1871c62b6939260bd1ab9b890151cfa470341b0416d", 20210101, none⟩,
  ⟨"civil_code_general_interp", "civil_code_general_interp", "1eb3db4c3ab8b3e11fe2a6cd045a6a073629c20c2ef00c0ab42d89c8a5de109c", 20220301, none⟩,
  ⟨"civil_code_personality", "civil_code_personality", "2257c553755c426f65985fcd5fbcf244fc70c1209e0685567396d69b2b5bb618", 20210101, none⟩,
  ⟨"civil_code_property", "civil_code_property", "3f1403412d6146d78d0fc00e805679cbb1ff05a8b59d10491c56c075961d4c0d", 20210101, none⟩,
  ⟨"civil_code_property_interp1", "civil_code_property_interp1", "0c0e8ee56494ab0c7d0e0de5e51286f25bdc5d25687aa07481f382a002bc274b", 20210101, none⟩,
  ⟨"civil_code_security_interp", "civil_code_security_interp", "e33dac4ffefbbbed5574ea76184a519e6ec97fe3fc03deb0ca4bf1a90899daa2", 20210101, none⟩,
  ⟨"civil_code_succession", "civil_code_succession", "695f35a7f487e009ac2785a7f40c54d88856bd7bc55ef5f033f1a3a53a7e6f95", 20210101, none⟩,
  ⟨"civil_code_succession_interp1", "civil_code_succession_interp1", "5dc92c62a6e0fe6cd520d64a17906e144b2346ae955d2343ea49f7f645098045", 20210101, none⟩,
  ⟨"civil_code_supplementary", "civil_code_supplementary", "e3cd6c133271edc2f682f08a1b32b68c9f2c228ab0ae4b5aa6d1ce9f96085a53", 20210101, none⟩,
  ⟨"civil_code_time_effect", "civil_code_time_effect", "20d6cd040de6b7a222aa964d23f7e4c227db69bbecf188705a6063eedbd64711", 20210101, none⟩,
  ⟨"civil_code_tort", "civil_code_tort", "ce526dd7aadba1d8cf201b994a473a8ea5591d93ff3d842b0aa66a34ce0ad77c", 20210101, none⟩,
  ⟨"civil_code_tort_interp1", "civil_code_tort_interp1", "99fcddd921fab4cb519a3db3bc483e8528e5cb218b82a4289733d00df839c748", 20240927, none⟩,
  ⟨"civil_criminal_overlap", "civil_criminal_overlap", "261a42b0b331bc51d5f3e56665b0390fcd0a245f5d34ab8518b1c8660ab012f1", 20260922, none⟩,
  ⟨"civil_limitation_interp", "civil_limitation_interp", "3999c2a6b624318f98c23c98725edaac16b99185c16bc968ff37342e1953634b", 20210101, none⟩,
  ⟨"company_law", "company_law", "9eb5d5fff2cb4f6afddb839bd5b3bd69c84c263916029c4f635455d5bac1d22f", 20240701, none⟩,
  ⟨"condominium_ownership_interp", "condominium_ownership_interp", "4b2dbee689e84c6254e16eea2b50b01093fac7c99a71d315fa013637e9098474", 20210101, none⟩,
  ⟨"construction_contract_interp1", "construction_contract_interp1", "f931bdc3dea05a5df7cd33adf525a679a7fe77bcb280df835502595cda9a2060", 20210101, none⟩,
  ⟨"construction_contract_interp2", "construction_contract_interp2", "fe236bbf8ee16b72054937e93dc93fa8721e4e0cbe58bc28bf1db2caaf005243", 20260630, none⟩,
  ⟨"consumer_protection_impl", "consumer_protection_impl", "8d99e00519e06e7c542f6208e321d5be4f8681457dbd1f2a57bb0cff3dc54e58", 20240701, none⟩,
  ⟨"consumer_protection_law", "consumer_protection_law", "88373eb7ee5cd3e3f156b20b2e192f3dd3601a035a3e4591ec56500498e151b9", 20140315, none⟩,
  ⟨"criminal_law_general", "criminal_law_general", "0128ce021a6855201cf43d80729eecd80dd25be0210b4a8afc84df6e5f310527", 20240301, none⟩,
  ⟨"ecological_punitive_interp", "ecological_punitive_interp", "c08b96845875f2b417069feec124525dae9005f472412931c05aceee18bce633", 20260815, none⟩,
  ⟨"ecological_tort_interp", "ecological_tort_interp", "83a825a10a3574030d37295d97e0da71e4f6de586ffaeca7da09e5a67a5b223a", 20260815, none⟩,
  ⟨"enterprise_bankruptcy_law", "enterprise_bankruptcy_law", "1f33e8f164cb67787f6cde3f2912a32db50b60db7425ea087b74a4ea1214a485", 20070601, none⟩,
  ⟨"facial_recognition_rules", "facial_recognition_rules", "09a1b4e7faf1ee8541eba152061c26905964fd9ce53aaa0414dc4c559dde650b", 20210801, none⟩,
  ⟨"flexible_retirement_interim_measures", "flexible_retirement_interim_measures", "a148c332bfca31683da69259cbd6a62b3c61a2d592917d25594a36cc7872ad55", 20250101, none⟩,
  ⟨"gradual_retirement_decision", "gradual_retirement_decision", "6329e98d80b0f91a3ce0ac2b235acdc88633dddb7bf767a5029da7152e59540f", 20250101, none⟩,
  ⟨"income_tax_impl", "income_tax_impl", "a446e421817436caf81febc10edf2b320f9a74a7c30779f57624f47803003b43", 20190101, none⟩,
  ⟨"income_tax_law", "income_tax_law", "09f7537808cedd341e04822c4f26442ae5b85d37462619beff5fe3e61359beb3", 20190101, none⟩,
  ⟨"insurance_law_2015_article_56", "insurance_law_2015_article_56", "91e1fc865010654e6286ae163f4b227cc7c94efc6fbf0719b174519ad5015aff", 20150424, none⟩,
  ⟨"ip_punitive_interp", "ip_punitive_interp", "f45a0077ac9528f3e6e2dbfb6d97158f8729f1c9a0c4b6981bc4b760d203e9b1", 20260501, none⟩,
  ⟨"labor_arbitration_law", "labor_arbitration_law", "2501af39ba4bfc9402123cd3f5143043cc155da3c5aa4febe15e7e0e3f2a5e12", 20080501, none⟩,
  ⟨"labor_contract_law", "labor_contract_law", "cb6a849c083e0464424b755966ed0f9e1d1e2838b7a6a403de567d6987101428", 20130701, none⟩,
  ⟨"labor_contract_law", "labor_contract_law_2007", "18dc985add806fafb1735bc636b449324ce06e6082fe3cf093f426e6096c97d0", 20080101, some (20130701, .superseded)⟩,
  ⟨"labor_contract_law_impl", "labor_contract_law_impl", "fa82debe3041fe1265755258280c5403cdcbba8b40bcb6b162655a714c0aeed0", 20080918, none⟩,
  ⟨"labor_dispatch_interim_rules", "labor_dispatch_interim_rules", "43274183740f705652605473c741b0d3f00d252931e4a5a9461f8052cec6b4ee", 20140301, none⟩,
  ⟨"labor_dispute_interp1", "labor_dispute_interp1", "db612c418a0359ef1b28521be10a03a2569c999e89940246b1a89cd69b4d21d9", 20210101, none⟩,
  ⟨"labor_dispute_interp2", "labor_dispute_interp2", "4ccd4c85abdb96c41183004340b8fae6e4ccf683e21a5b96d09c7263df6b2540", 20250901, none⟩,
  ⟨"legislation_law", "legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", 20230315, none⟩,
  ⟨"legislation_law", "legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", 20150315, some (20230315, .superseded)⟩,
  ⟨"mineral_resources_interp", "mineral_resources_interp", "04a399788b506e07d37b96a09001e407d2556050babe70f0f76820b450695de8", 20260201, none⟩,
  ⟨"occupational_annuity_measures", "occupational_annuity_measures", "d2e198a14ea17c5bf74330f0e8a9bff44d4925c252830150dda97144391ae5c8", 20141001, none⟩,
  ⟨"online_consumer_interp1", "online_consumer_interp1", "c960c06803a7f82e87a8dabbaaae222f2d5e7ecbce2eb9ad7163c7008d22b036", 20220315, none⟩,
  ⟨"pension_system_transition", "pension_system_transition", "3fc087ffe19f96cb569289c529b15301c9eadff1506f0ee9c8c81cf23be7bf2c", 20140701, none⟩,
  ⟨"personal_injury_interp", "personal_injury_interp", "d376c3675ede926f496c6ff69a38c4f49c1b6b2dc912b5081b6ef992e0beb1da", 20220501, none⟩,
  ⟨"private_lending_interp", "private_lending_interp", "55572d29a91cbc092d11bc4183a7857fbe4187e1cebc3bab0871a4b04dd6bcdc", 20210101, none⟩,
  ⟨"property_service_interp", "property_service_interp", "f9a65c06dfeb9dd1d0cf95657a7c573787d667325c74add1bd6ba7e228b6c90d", 20210101, none⟩,
  ⟨"public_institution_personnel_interp", "public_institution_personnel_interp", "3c50b90c28d5c656742cb07eaeeb82a6269c52f74829fee4282fc7c63898f659", 20030905, none⟩,
  ⟨"public_institution_service_reply", "public_institution_service_reply", "8b1bca6072acc6daf352a4dd2266039dfedc0246a0d3d78bd5a8fc1f0e9f5ead", 20260730, none⟩,
  ⟨"road_traffic_safety_law", "road_traffic_safety_law", "11e91bdb5e06c449a1ba092e9b855503cda0551fdc3b146b4f1ec05993e65d0d", 20210429, none⟩,
  ⟨"road_traffic_safety_law_impl", "road_traffic_safety_law_impl", "a5d54cbc2fcf44e0c3050cc645a048188090b53f78dacdfe08258e9c1b4fd17d", 20171007, none⟩,
  ⟨"sale_contract_interp", "sale_contract_interp", "7f4d49926b5999ad00a140e751f2c1dedf047555ce658b18e09fb47b57df01d4", 20210101, none⟩,
  ⟨"social_insurance_law", "social_insurance_law", "c783f211b630497a43254a13369dd9e84867b83adbbd415dee10ef15b9874e26", 20181229, none⟩,
  ⟨"trade_union_law_interp", "trade_union_law_interp", "7ccf5462b5964e7374cde5b35b90a166bc32fd0b022a8f50529c97120b0a35ff", 20210101, none⟩,
  ⟨"traffic_accident_interp1", "traffic_accident_interp1", "65ebc39af05c5b398920a0754dc7ff79f1cc0fc38044cf544e7d51f4f9ca33ef", 20210101, none⟩,
  ⟨"traffic_accident_interp2", "traffic_accident_interp2", "5e693cd99ec3688b851c5ff0b175fe66437e2a9f3d847a519e9951eaf9fa984a", 20260630, none⟩,
  ⟨"unemployment_benefit_measures", "unemployment_benefit_measures", "69494bc6afaa9b5800f9a3f082b5a49095ac4abbb61331c82f6974af4bfef7db", 20240614, none⟩,
  ⟨"unemployment_insurance_regulation", "unemployment_insurance_regulation", "c431739a5aa7714ad7cc0897ef3bdd0d87c6898573a0c14008a3561f1fe01630", 19990122, none⟩,
  ⟨"work_injury_admin_interp", "work_injury_admin_interp", "5895c4733255e95ea4e446be3c3ec1d8eb16f35c201e1295e144551b6bed5e84", 20140901, none⟩]

def events : List Event := [
  { id := "labor_contract_law_2012_amendment", kind := .amendment, decided := 20121228, effective := 20130701,
    source := "https://www.beijing.gov.cn/zhengce/zhengcefagui/qtwj/201307/t20130701_780700.html", authority := none,
    oldEditions := ["labor_contract_law_2007"], newEditions := ["labor_contract_law"],
    changes := [⟨[⟨"labor_contract_law_2007", "18dc985add806fafb1735bc636b449324ce06e6082fe3cf093f426e6096c97d0", ⟨57, 0⟩, []⟩], [⟨"labor_contract_law", "cb6a849c083e0464424b755966ed0f9e1d1e2838b7a6a403de567d6987101428", ⟨57, 0⟩, []⟩]⟩, ⟨[⟨"labor_contract_law_2007", "18dc985add806fafb1735bc636b449324ce06e6082fe3cf093f426e6096c97d0", ⟨63, 0⟩, []⟩], [⟨"labor_contract_law", "cb6a849c083e0464424b755966ed0f9e1d1e2838b7a6a403de567d6987101428", ⟨63, 0⟩, []⟩]⟩, ⟨[⟨"labor_contract_law_2007", "18dc985add806fafb1735bc636b449324ce06e6082fe3cf093f426e6096c97d0", ⟨66, 0⟩, []⟩], [⟨"labor_contract_law", "cb6a849c083e0464424b755966ed0f9e1d1e2838b7a6a403de567d6987101428", ⟨66, 0⟩, []⟩]⟩, ⟨[⟨"labor_contract_law_2007", "18dc985add806fafb1735bc636b449324ce06e6082fe3cf093f426e6096c97d0", ⟨92, 0⟩, []⟩], [⟨"labor_contract_law", "cb6a849c083e0464424b755966ed0f9e1d1e2838b7a6a403de567d6987101428", ⟨92, 0⟩, []⟩]⟩] },
  { id := "legislation_law_2023_amendment", kind := .amendment, decided := 20230313, effective := 20230315,
    source := "https://www.shanghai.gov.cn/2023lhdt/20230314/03e15c5216414b09a5e3b9bf2f7674a3.html", authority := none,
    oldEditions := ["legislation_law_2015"], newEditions := ["legislation_law"],
    changes := [⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨3, 0⟩, []⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨3, 0⟩, []⟩, ⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨4, 0⟩, []⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨61, 0⟩, []⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨65, 0⟩, []⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨61, 0⟩, [1]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨65, 0⟩, [1]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨61, 0⟩, [2]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨65, 0⟩, [2]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨61, 0⟩, [3]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨65, 0⟩, [3]⟩]⟩, ⟨[], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨65, 0⟩, [4]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, []⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨80, 0⟩, []⟩, ⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, []⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [1]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨80, 0⟩, []⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [2]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, [1]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [3]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, [2]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [4]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, [3]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [5]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, [4]⟩]⟩, ⟨[⟨"legislation_law_2015", "b4e5672d330f9003d22908e96210f7f4e3fd9e6428a7c30e7052040b0386f2d6", ⟨72, 0⟩, [6]⟩], [⟨"legislation_law", "06a35b0c02323123b49267574ecbd72ace1f99b8d6d6a98d4744f61f531717ce", ⟨81, 0⟩, [5]⟩]⟩] }]

def archivedStatutes : List Statute :=
  [CnLaw.Generated.LegislationLaw2015.statute, CnLaw.Generated.LaborContractLaw2007.statute]

end CnLaw.Generated.EditionHistory
