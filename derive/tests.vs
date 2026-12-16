package serial_derive

import { parseStr, DeriveInput } from "syntax"

func errOfSer(src: &string) -> String {
    let input: DeriveInput = parseStr(src).unwrap()
    match expandSerialize(&input) {
        Ok(_) => panic("expected error for: {}", src)
        Err(e) => e.messages()[0].clone()
    }
}

func errOfDe(src: &string) -> String {
    let input: DeriveInput = parseStr(src).unwrap()
    match expandDeserialize(&input) {
        Ok(_) => panic("expected error for: {}", src)
        Err(e) => e.messages()[0].clone()
    }
}

@test
func invalidAttributeErrors() {
    assert(errOfSer("@serial(bogus) struct S { x: int32 }").contains("unknown serial container attribute `bogus`"))
    assert(errOfSer("struct S { @serial(nope) x: int32 }").contains("unknown serial field attribute `nope`"))
    assert(errOfSer("enum E { @serial(nope) A }").contains("unknown serial variant attribute `nope`"))
    assert(errOfSer("@serial(content = \"c\") enum E { A }").contains("requires `@serial(tag = ...)`"))
    assert(errOfSer("@serial(untagged, tag = \"t\") enum E { A }").contains("both untagged and tagged"))
    assert(errOfSer("@serial(transparent) enum E { A }").contains("cannot be used on enums"))
    assert(errOfSer("@serial(transparent) struct S { a: int32; b: int32 }").contains("exactly one non-skipped field"))
    assert(errOfDe("enum E { @serial(other) A(int32) }").contains("unit variant"))
    assert(errOfSer("struct S { @serial(flatten, skip) a: int32 }").contains("cannot be combined with `skip`"))
    assert(errOfSer("@serial(tag = \"t\") enum E { Pair(int32, int32) }").contains("cannot contain tuple variants"))
    assert(errOfDe("@serial(from = \"int32\", tryFrom = \"int32\") struct S { a: int32 }").contains("cannot have both"))
    assert(errOfSer("union U { a: int32 }").contains("does not support derive for unions"))
    assert(errOfSer("@serial(renameAll = \"bogus_case\") struct S { a: int32 }").contains("unknown rename rule"))
}

@test
func caseConversions() {
    assertEq(RenameRule.SnakeCase.applyToField("pipelineTag"), "pipeline_tag")
    assertEq(RenameRule.KebabCase.applyToField("firstName"), "first-name")
    assertEq(RenameRule.ScreamingSnakeCase.applyToField("maxTokens"), "MAX_TOKENS")
    assertEq(RenameRule.CamelCase.applyToField("snake_field"), "snakeField")
    assertEq(RenameRule.PascalCase.applyToField("snake_field"), "SnakeField")
    assertEq(RenameRule.SnakeCase.applyToVariant("EmptyUnit"), "empty_unit")
    assertEq(RenameRule.CamelCase.applyToVariant("EmptyUnit"), "emptyUnit")
    assertEq(RenameRule.ScreamingKebabCase.applyToVariant("EmptyUnit"), "EMPTY-UNIT")
}
