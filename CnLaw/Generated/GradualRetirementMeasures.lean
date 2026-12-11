import CnLaw.Kernel.Basic

/-!
# CnLaw.Generated.GradualRetirementMeasures — 国务院关于渐进式延迟法定退休年龄的办法（自动生成结构骨架）

来源：`corpus/gradual_retirement_measures.md`
共 9 条，11 款，0 项。
请勿手工修改本文件；更新请运行 `python scripts/build_skeleton.py`。
-/

namespace CnLaw.Generated.GradualRetirementMeasures
open CnLaw

def sec_1 : Sec :=
  { id := "gradual_retirement_measures#art1"
    lawId := "gradual_retirement_measures"
    articleNo := 1
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 11 }

def sec_2 : Sec :=
  { id := "gradual_retirement_measures#art2"
    lawId := "gradual_retirement_measures"
    articleNo := 2
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := [OpenTextureTag.discretionaryMay]
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 13 }

def sec_3 : Sec :=
  { id := "gradual_retirement_measures#art3"
    lawId := "gradual_retirement_measures"
    articleNo := 3
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := [OpenTextureTag.discretionaryMay]
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 15 }

def sec_4 : Sec :=
  { id := "gradual_retirement_measures#art4"
    lawId := "gradual_retirement_measures"
    articleNo := 4
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 17 }

def sec_5 : Sec :=
  { id := "gradual_retirement_measures#art5"
    lawId := "gradual_retirement_measures"
    articleNo := 5
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 19 }

def sec_6 : Sec :=
  { id := "gradual_retirement_measures#art6"
    lawId := "gradual_retirement_measures"
    articleNo := 6
    status := Status.inForce
    subs := [("1", Status.inForce), ("2", Status.inForce), ("3", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 21 }

def sec_7 : Sec :=
  { id := "gradual_retirement_measures#art7"
    lawId := "gradual_retirement_measures"
    articleNo := 7
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 27 }

def sec_8 : Sec :=
  { id := "gradual_retirement_measures#art8"
    lawId := "gradual_retirement_measures"
    articleNo := 8
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := [OpenTextureTag.discretionaryMay]
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 29 }

def sec_9 : Sec :=
  { id := "gradual_retirement_measures#art9"
    lawId := "gradual_retirement_measures"
    articleNo := 9
    status := Status.inForce
    subs := [("1", Status.inForce)]
    openTexture := []
    sourceFile := "corpus/gradual_retirement_measures.md"
    lineNo := 31 }

def sections : List Sec :=
  [sec_1, sec_2, sec_3, sec_4, sec_5, sec_6, sec_7, sec_8, sec_9]

def statute : Statute :=
  { id := "gradual_retirement_measures"
    titleZh := "国务院关于渐进式延迟法定退休年龄的办法"
    titleEn := "State Council Measures for Gradually Raising the Statutory Retirement Age"
    level := NormLevel.nationalLaw
    enactedDate := "2024-09-13"
    effectiveDate := "2025-01-01"
    chinaLawPath := ""
    expectedStartArticle := 1
    sections := sections }

end CnLaw.Generated.GradualRetirementMeasures
