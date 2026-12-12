import CnLaw.Kernel.Basic

/-!
# CnLaw.Generated.IitTransitionNotice — 财政部 税务总局关于个人所得税法修改后有关优惠政策衔接问题的通知（自动生成结构骨架）

来源：`corpus/iit_transition_notice.md`
共 1 个无条号正文节点，9 款，24 项。
请勿手工修改本文件；更新请运行 `python scripts/build_skeleton.py`。
-/

namespace CnLaw.Generated.IitTransitionNotice
open CnLaw

def sec_0 : Sec :=
  { id := "iit_transition_notice#body"
    lawId := "iit_transition_notice"
    articleNo := 0
    status := Status.inForce
    subs := [("1", Status.inForce), ("2", Status.inForce), ("3", Status.inForce), ("4", Status.inForce), ("5", Status.inForce), ("6", Status.inForce), ("7", Status.inForce), ("8", Status.inForce), ("9", Status.inForce)]
    childPaths := [[1, 1], [1, 2], [2, 1], [2, 2], [2, 3], [5, 1], [5, 2], [5, 3], [7, 1], [7, 2], [9, 1], [9, 2], [9, 3], [9, 4], [9, 5], [9, 6], [9, 7], [9, 8], [9, 9], [9, 10], [9, 11], [9, 12], [9, 13], [9, 14]]
    openTexture := [OpenTextureTag.discretionaryMay]
    sourceFile := "corpus/iit_transition_notice.md"
    lineNo := 13 }

def sections : List Sec :=
  [sec_0]

def statute : Statute :=
  { id := "iit_transition_notice"
    titleZh := "财政部 税务总局关于个人所得税法修改后有关优惠政策衔接问题的通知"
    titleEn := "Notice on Transitional Preferences Following the Individual Income Tax Law Amendment"
    level := NormLevel.normativeDocument
    enactedDate := "2018-12-27"
    effectiveDate := "2019-01-01"
    chinaLawPath := ""
    expectedStartArticle := 0
    sections := sections }

end CnLaw.Generated.IitTransitionNotice
