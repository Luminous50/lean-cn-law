import CnLaw.Kernel.Basic

/-!
# CnLaw.Generated.ShenzhenWagePaymentArticle14 — 深圳市员工工资支付条例（第十四条节录）（自动生成结构骨架）

来源：`corpus/shenzhen_wage_payment_article_14.md`
共 1 条，2 款，0 项。
请勿手工修改本文件；更新请运行 `python scripts/build_skeleton.py`。
-/

namespace CnLaw.Generated.ShenzhenWagePaymentArticle14
open CnLaw

def sec_14 : Sec :=
  { id := "shenzhen_wage_payment_article_14#art14"
    lawId := "shenzhen_wage_payment_article_14"
    articleNo := 14
    status := Status.inForce
    subs := [("1", Status.inForce), ("2", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/shenzhen_wage_payment_article_14.md"
    lineNo := 9 }

def sections : List Sec :=
  [sec_14]

def statute : Statute :=
  { id := "shenzhen_wage_payment_article_14"
    titleZh := "深圳市员工工资支付条例（第十四条节录）"
    titleEn := "Shenzhen Regulations on Payment of Employee Wages (Article 14 excerpt)"
    level := NormLevel.localRegulation
    enactedDate := "2004-08-27"
    effectiveDate := "2025-12-05"
    chinaLawPath := ""
    expectedStartArticle := 14
    sections := sections }

end CnLaw.Generated.ShenzhenWagePaymentArticle14
