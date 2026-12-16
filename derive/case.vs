package serial_derive

/// Case-conversion rules for `@serial(renameAll = "…")` (serde's `RenameRule`).
@derive(Clone, Copy, PartialEq, Debug)
public enum RenameRule {
    None
    LowerCase
    UpperCase
    PascalCase
    CamelCase
    SnakeCase
    ScreamingSnakeCase
    KebabCase
    ScreamingKebabCase
}

implement RenameRule {
    public func fromStr(name: &string) -> Option<RenameRule> {
        match name {
            "lowercase" => Some(RenameRule.LowerCase)
            "UPPERCASE" => Some(RenameRule.UpperCase)
            "PascalCase" => Some(RenameRule.PascalCase)
            "camelCase" => Some(RenameRule.CamelCase)
            "snake_case" => Some(RenameRule.SnakeCase)
            "SCREAMING_SNAKE_CASE" => Some(RenameRule.ScreamingSnakeCase)
            "kebab-case" => Some(RenameRule.KebabCase)
            "SCREAMING-KEBAB-CASE" => Some(RenameRule.ScreamingKebabCase)
            _ => None
        }
    }

    /// Applies this rule to an enum variant name (assumed PascalCase, as in serde).
    public func applyToVariant(&self, variant: &string) -> String {
        match *self {
            RenameRule.None | RenameRule.PascalCase => variant.toString()
            RenameRule.LowerCase => variant.toLowercase()
            RenameRule.UpperCase => variant.toUppercase()
            RenameRule.CamelCase => {
                let bytes = variant.asBytes()
                if bytes.isEmpty() {
                    return String.new()
                }
                var out = String.new()
                var first = true
                for ch in variant.chars() {
                    if first {
                        out.pushStr(ch.toLowercase().toString().asStr())
                        first = false
                    } else {
                        out.push(ch)
                    }
                }
                out
            }
            RenameRule.SnakeCase => pascalToSeparated(variant, '_', false)
            RenameRule.ScreamingSnakeCase => pascalToSeparated(variant, '_', true)
            RenameRule.KebabCase => pascalToSeparated(variant, '-', false)
            RenameRule.ScreamingKebabCase => pascalToSeparated(variant, '-', true)
        }
    }

    /// Applies this rule to a struct field name (supports both camelCase and snake_case inputs).
    public func applyToField(&self, field: &string) -> String {
        match *self {
            RenameRule.None => field.toString()
            RenameRule.LowerCase => field.toLowercase()
            RenameRule.UpperCase => field.toUppercase()
            RenameRule.PascalCase => wordsToPascal(field)
            RenameRule.CamelCase => wordsToCamel(field)
            RenameRule.SnakeCase => toSeparated(field, '_', false)
            RenameRule.ScreamingSnakeCase => toSeparated(field, '_', true)
            RenameRule.KebabCase => toSeparated(field, '-', false)
            RenameRule.ScreamingKebabCase => toSeparated(field, '-', true)
        }
    }
}

func pascalToSeparated(input: &string, sep: char, upper: bool) -> String {
    var out = String.new()
    var first = true
    for ch in input.chars() {
        if !first && ch.isUppercase() {
            out.push(sep)
        }
        if upper {
            out.pushStr(ch.toUppercase().toString().asStr())
        } else {
            out.pushStr(ch.toLowercase().toString().asStr())
        }
        first = false
    }
    out
}

/// Splits a Vertex field name (which may be `camelCase` or `snake_case`) into words,
/// joining them with `sep` in lower or upper case.
func toSeparated(input: &string, sep: char, upper: bool) -> String {
    var out = String.new()
    var prevWasSep = false
    var first = true
    for ch in input.chars() {
        if ch == '_' || ch == '-' {
            if !first && !prevWasSep {
                out.push(sep)
                prevWasSep = true
            }
            continue
        }
        if !first && !prevWasSep && ch.isUppercase() {
            out.push(sep)
        }
        if upper {
            out.pushStr(ch.toUppercase().toString().asStr())
        } else {
            out.pushStr(ch.toLowercase().toString().asStr())
        }
        prevWasSep = false
        first = false
    }
    out
}

func wordsToPascal(input: &string) -> String {
    var out = String.new()
    var capitalize = true
    for ch in input.chars() {
        if ch == '_' || ch == '-' {
            capitalize = true
            continue
        }
        if capitalize {
            out.pushStr(ch.toUppercase().toString().asStr())
            capitalize = false
        } else {
            out.push(ch)
        }
    }
    out
}

func wordsToCamel(input: &string) -> String {
    let pascal = wordsToPascal(input)
    RenameRule.CamelCase.applyToVariant(pascal.asStr())
}
