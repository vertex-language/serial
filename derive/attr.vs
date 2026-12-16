package serial_derive

import { Ident, Span, TokenStream } from "macros"
import {
    Attribute, Data, DeriveInput, Error, Expr, ExprLit, Field, Fields,
    Lit, LitStr, ParseBuffer, ParseNestedMeta, Path, PathArguments, PathSegment, Result, Type,
    Variant, WherePredicate, parseStr, spanOf
} from "syntax"

/// How an enum is tagged on the wire.
@derive(Clone, PartialEq)
public enum TagType {
    /// Default: `{"Variant": ...}`
    External
    /// `@serial(tag = "type")`
    Internal { tag: String }
    /// `@serial(tag = "t", content = "c")`
    Adjacent { tag: String; content: String }
    /// `@serial(untagged)`
    None
}

/// `@serial(default)` or `@serial(default = "path")`.
@derive(Clone)
public enum DefaultAttr {
    None
    Default
    Path(Path)
}

/// Container-level `@serial(…)` attributes.
@derive(Clone)
public struct ContainerAttrs {
    public nameSer: String
    public nameDe: String
    public renameAllSer: RenameRule
    public renameAllDe: RenameRule
    public renameAllFieldsSer: RenameRule
    public renameAllFieldsDe: RenameRule
    public denyUnknownFields: bool
    public tag: TagType
    public serBound: Option<Vec<WherePredicate>>
    public deBound: Option<Vec<WherePredicate>>
    public defaultAttr: DefaultAttr
    public remote: Option<Path>
    public transparent: bool
    public fromType: Option<Type>
    public tryFromType: Option<Type>
    public intoType: Option<Type>
    public cratePath: Path
    public expecting: Option<String>
    public variantIdentifier: bool
    public fieldIdentifier: bool
    /// Whether `tag` was set explicitly (also valid on a struct to emit a tag field).
    public structTag: Option<String>
}

/// Variant-level `@serial(…)` attributes.
@derive(Clone)
public struct VariantAttrs {
    public nameSer: String
    public nameDe: String
    public aliases: Vec<String>
    public renameAllSer: RenameRule
    public renameAllDe: RenameRule
    public skipSerializing: bool
    public skipDeserializing: bool
    public serializeWith: Option<Path>
    public deserializeWith: Option<Path>
    public serBound: Option<Vec<WherePredicate>>
    public deBound: Option<Vec<WherePredicate>>
    public borrow: Option<Vec<String>>
    public other: bool
    public untagged: bool
}

/// Field-level `@serial(…)` attributes.
@derive(Clone)
public struct FieldAttrs {
    public nameSer: String
    public nameDe: String
    public aliases: Vec<String>
    public defaultAttr: DefaultAttr
    public flatten: bool
    public skipSerializing: bool
    public skipDeserializing: bool
    public skipSerializingIf: Option<Path>
    public serializeWith: Option<Path>
    public deserializeWith: Option<Path>
    public borrow: Option<Vec<String>>
    public serBound: Option<Vec<WherePredicate>>
    public deBound: Option<Vec<WherePredicate>>
    public getter: Option<Path>
}

/// Parses a `LitStr` from `meta.value()?`.
func parseLitStr(meta: &mut ParseNestedMeta) -> Result<LitStr> {
    let value = meta.value()?
    value.parse<LitStr>()
}

/// Parses a Vertex `Path` inside a string literal: `"Option.isNone"`.
func parsePathLit(meta: &mut ParseNestedMeta) -> Result<Path> {
    let s = parseLitStr(meta)?
    s.parse<Path>()
}

/// Parses a Vertex `Type` inside a string literal: `"MyType"`.
func parseTypeLit(meta: &mut ParseNestedMeta) -> Result<Type> {
    let s = parseLitStr(meta)?
    s.parse<Type>()
}

/// Parses a comma-separated list of `WherePredicate`s inside a string literal.
func parsePredicatesLit(s: &LitStr) -> Result<Vec<WherePredicate>> {
    let text = s.value()
    if text.trim().isEmpty() {
        return Ok(Vec.new())
    }
    let tokens: TokenStream = match text.asStr().parse() {
        Ok(t) => t
        Err(e) => return Err(Error.new(s.span(), format("invalid bound `{text}`: {e}").asStr()))
    }
    var buf = ParseBuffer.new(tokens)
    buf.end = s.span()
    var out: Vec<WherePredicate> = Vec.new()
    while !buf.isEmpty() {
        out.push(buf.parse<WherePredicate>()?)
        if buf.eatPunct(",").isNone() {
            break
        }
    }
    buf.expectEnd()?
    Ok(out)
}

/// Parses `name = "..."` or `name(serialize = "...", deserialize = "...")`.
func parseSerDeStr(meta: &mut ParseNestedMeta, attrName: &string) -> Result<(Option<(String, Span)>, Option<(String, Span)>)> {
    if meta.input.peekPunct("=") {
        let s = parseLitStr(meta)?
        let v = s.value()
        let sp = s.span()
        return Ok((Some((v.clone(), sp)), Some((v, sp))))
    }
    var ser: Option<(String, Span)> = None
    var de: Option<(String, Span)> = None
    meta.parseNestedMeta(func(nested) {
        if nested.path.isIdent("serialize") {
            if ser.isSome() {
                return Err(nested.error(format("duplicate serial `{attrName}(serialize = ...)`").asStr()))
            }
            let s = parseLitStr(nested)?
            ser = Some((s.value(), s.span()))
            Ok(())
        } else if nested.path.isIdent("deserialize") {
            if de.isSome() {
                return Err(nested.error(format("duplicate serial `{attrName}(deserialize = ...)`").asStr()))
            }
            let s = parseLitStr(nested)?
            de = Some((s.value(), s.span()))
            Ok(())
        } else {
            Err(nested.error(format("unknown serial `{attrName}` attribute `{}`", nested.path.toText()).asStr()))
        }
    })?
    Ok((ser, de))
}

/// Parses `bound = "..."` or `bound(serialize = "...", deserialize = "...")`.
func parseBoundAttr(meta: &mut ParseNestedMeta) -> Result<(Option<Vec<WherePredicate>>, Option<Vec<WherePredicate>>)> {
    if meta.input.peekPunct("=") {
        let s = parseLitStr(meta)?
        let preds = parsePredicatesLit(&s)?
        return Ok((Some(preds.clone()), Some(preds)))
    }
    var ser: Option<Vec<WherePredicate>> = None
    var de: Option<Vec<WherePredicate>> = None
    meta.parseNestedMeta(func(nested) {
        if nested.path.isIdent("serialize") {
            let s = parseLitStr(nested)?
            ser = Some(parsePredicatesLit(&s)?)
            Ok(())
        } else if nested.path.isIdent("deserialize") {
            let s = parseLitStr(nested)?
            de = Some(parsePredicatesLit(&s)?)
            Ok(())
        } else {
            Err(nested.error(format("unknown serial `bound` attribute `{}`", nested.path.toText()).asStr()))
        }
    })?
    Ok((ser, de))
}

/// Parses `borrow` or `borrow = "a + b"`.
func parseBorrowAttr(meta: &mut ParseNestedMeta) -> Result<Vec<String>> {
    if !meta.input.peekPunct("=") {
        return Ok(Vec.new())
    }
    let s = parseLitStr(meta)?
    let text = s.value()
    var out: Vec<String> = Vec.new()
    for part in text.asStr().split("+") {
        let trimmed = part.trim()
        let cleaned = match trimmed.stripPrefix("'") {
            Some(rest) => rest
            None => trimmed
        }
        if !cleaned.isEmpty() {
            out.push(cleaned.toString())
        }
    }
    Ok(out)
}

/// Appends `.serialize` or `.deserialize` to a module path from `@serial(with = "module")`.
func pathWithSuffix(base: &Path, funcName: &string) -> Path {
    var p = base.clone()
    let sp = base.span()
    p.segments.push(PathSegment { ident: Ident.new(funcName, sp), arguments: PathArguments.None })
    p
}

func parseRenameRuleChecked(text: &string, span: Span) -> Result<RenameRule> {
    match RenameRule.fromStr(text) {
        Some(r) => Ok(r)
        None => Err(Error.new(span, format("unknown rename rule `{text}`").asStr()))
    }
}

/// Strips raw prefix `r#` from an identifier's string name.
public func unrawName(ident: &Ident) -> String {
    let s = ident.toString()
    match s.asStr().stripPrefix("r#") {
        Some(rest) => rest.toString()
        None => s
    }
}

/// Parses container-level `@serial(…)` attributes from `input`.
public func parseContainerAttrs(input: &DeriveInput) -> Result<ContainerAttrs> {
    let defaultName = unrawName(&input.ident)
    var nameSer: Option<String> = None
    var nameDe: Option<String> = None
    var renameAllSer = RenameRule.None
    var renameAllDe = RenameRule.None
    var renameAllFieldsSer = RenameRule.None
    var renameAllFieldsDe = RenameRule.None
    var denyUnknownFields = false
    var tag: Option<(String, Span)> = None
    var content: Option<(String, Span)> = None
    var untagged: Option<Span> = None
    var serBound: Option<Vec<WherePredicate>> = None
    var deBound: Option<Vec<WherePredicate>> = None
    var defaultAttr = DefaultAttr.None
    var hasDefault = false
    var remote: Option<Path> = None
    var transparent: Option<Span> = None
    var fromType: Option<(Type, Span)> = None
    var tryFromType: Option<(Type, Span)> = None
    var intoType: Option<Type> = None
    var cratePath: Option<Path> = None
    var expecting: Option<String> = None
    var variantIdentifier: Option<Span> = None
    var fieldIdentifier: Option<Span> = None

    for attr in input.attrs.iter() {
        if !attr.path().isIdent("serial") {
            continue
        }
        attr.parseNestedMeta(func(meta) {
            if meta.path.isIdent("rename") {
                let (s, d) = parseSerDeStr(meta, "rename")?
                if let Some((v, sp)) = s {
                    if nameSer.isSome() { return Err(Error.new(sp, "duplicate serial attribute `rename`")) }
                    nameSer = Some(v)
                }
                if let Some((v, sp)) = d {
                    if nameDe.isSome() { return Err(Error.new(sp, "duplicate serial attribute `rename`")) }
                    nameDe = Some(v)
                }
                Ok(())
            } else if meta.path.isIdent("renameAll") {
                let (s, d) = parseSerDeStr(meta, "renameAll")?
                if let Some((v, sp)) = s {
                    renameAllSer = parseRenameRuleChecked(v.asStr(), sp)?
                }
                if let Some((v, sp)) = d {
                    renameAllDe = parseRenameRuleChecked(v.asStr(), sp)?
                }
                Ok(())
            } else if meta.path.isIdent("renameAllFields") {
                let (s, d) = parseSerDeStr(meta, "renameAllFields")?
                if let Some((v, sp)) = s {
                    renameAllFieldsSer = parseRenameRuleChecked(v.asStr(), sp)?
                }
                if let Some((v, sp)) = d {
                    renameAllFieldsDe = parseRenameRuleChecked(v.asStr(), sp)?
                }
                Ok(())
            } else if meta.path.isIdent("denyUnknownFields") {
                if denyUnknownFields {
                    return Err(meta.error("duplicate serial attribute `denyUnknownFields`"))
                }
                denyUnknownFields = true
                Ok(())
            } else if meta.path.isIdent("tag") {
                if tag.isSome() {
                    return Err(meta.error("duplicate serial attribute `tag`"))
                }
                let s = parseLitStr(meta)?
                tag = Some((s.value(), s.span()))
                Ok(())
            } else if meta.path.isIdent("content") {
                if content.isSome() {
                    return Err(meta.error("duplicate serial attribute `content`"))
                }
                let s = parseLitStr(meta)?
                content = Some((s.value(), s.span()))
                Ok(())
            } else if meta.path.isIdent("untagged") {
                if untagged.isSome() {
                    return Err(meta.error("duplicate serial attribute `untagged`"))
                }
                untagged = Some(meta.path.span())
                Ok(())
            } else if meta.path.isIdent("bound") {
                let (s, d) = parseBoundAttr(meta)?
                if let Some(p) = s { serBound = Some(p) }
                if let Some(p) = d { deBound = Some(p) }
                Ok(())
            } else if meta.path.isIdent("default") {
                if hasDefault {
                    return Err(meta.error("duplicate serial attribute `default`"))
                }
                hasDefault = true
                if meta.input.peekPunct("=") {
                    defaultAttr = DefaultAttr.Path(parsePathLit(meta)?)
                } else {
                    defaultAttr = DefaultAttr.Default
                }
                Ok(())
            } else if meta.path.isIdent("remote") {
                if remote.isSome() {
                    return Err(meta.error("duplicate serial attribute `remote`"))
                }
                remote = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("transparent") {
                if transparent.isSome() {
                    return Err(meta.error("duplicate serial attribute `transparent`"))
                }
                transparent = Some(meta.path.span())
                Ok(())
            } else if meta.path.isIdent("from") {
                if fromType.isSome() {
                    return Err(meta.error("duplicate serial attribute `from`"))
                }
                let sp = meta.path.span()
                fromType = Some((parseTypeLit(meta)?, sp))
                Ok(())
            } else if meta.path.isIdent("tryFrom") {
                if tryFromType.isSome() {
                    return Err(meta.error("duplicate serial attribute `tryFrom`"))
                }
                let sp = meta.path.span()
                tryFromType = Some((parseTypeLit(meta)?, sp))
                Ok(())
            } else if meta.path.isIdent("into") {
                if intoType.isSome() {
                    return Err(meta.error("duplicate serial attribute `into`"))
                }
                intoType = Some(parseTypeLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("crate") {
                if cratePath.isSome() {
                    return Err(meta.error("duplicate serial attribute `crate`"))
                }
                var p = parsePathLit(meta)?
                for seg in p.segments.iterMut() {
                    seg.ident.setSpan(Span.callSite())
                }
                cratePath = Some(p)
                Ok(())
            } else if meta.path.isIdent("expecting") {
                if expecting.isSome() {
                    return Err(meta.error("duplicate serial attribute `expecting`"))
                }
                let s = parseLitStr(meta)?
                expecting = Some(s.value())
                Ok(())
            } else if meta.path.isIdent("variantIdentifier") {
                variantIdentifier = Some(meta.path.span())
                Ok(())
            } else if meta.path.isIdent("fieldIdentifier") {
                fieldIdentifier = Some(meta.path.span())
                Ok(())
            } else {
                Err(meta.error(format("unknown serial container attribute `{}`", meta.path.toText()).asStr()))
            }
        })?
    }

    // Validate container combinations.
    let isEnum = match &input.data {
        Data.Enum(_) => true
        Data.Struct(_) => false
        Data.Union(u) => return Err(Error.new(u.unionToken, "serial does not support derive for unions"))
    }
    if fromType.isSome() && tryFromType.isSome() {
        let (_, sp) = tryFromType.unwrap()
        return Err(Error.new(sp, "cannot have both `@serial(from = ...)` and `@serial(tryFrom = ...)`"))
    }
    if let Some(sp) = untagged {
        if tag.isSome() || content.isSome() {
            return Err(Error.new(sp, "enum cannot be both untagged and tagged"))
        }
        if !isEnum {
            return Err(Error.new(sp, "`@serial(untagged)` can only be used on enums"))
        }
    }
    if let Some((_, sp)) = &content {
        if tag.isNone() {
            return Err(Error.new(*sp, "`@serial(content = ...)` requires `@serial(tag = ...)`"))
        }
        if !isEnum {
            return Err(Error.new(*sp, "`@serial(content = ...)` can only be used on enums"))
        }
    }
    if let Some(sp) = transparent {
        if isEnum {
            return Err(Error.new(sp, "`@serial(transparent)` cannot be used on enums"))
        }
    }
    if let Some(sp) = variantIdentifier {
        if !isEnum {
            return Err(Error.new(sp, "`@serial(variantIdentifier)` can only be used on enums"))
        }
    }
    if let Some(sp) = fieldIdentifier {
        if !isEnum {
            return Err(Error.new(sp, "`@serial(fieldIdentifier)` can only be used on enums"))
        }
    }
    if variantIdentifier.isSome() && fieldIdentifier.isSome() {
        return Err(Error.new(fieldIdentifier.unwrap(), "cannot have both `variantIdentifier` and `fieldIdentifier`"))
    }

    let tagType = if untagged.isSome() {
        TagType.None
    } else if let Some((t, _)) = &tag {
        if isEnum {
            match &content {
                Some((c, _)) => TagType.Adjacent { tag: t.clone(), content: c.clone() }
                None => TagType.Internal { tag: t.clone() }
            }
        } else {
            TagType.External
        }
    } else {
        TagType.External
    }
    let structTag = if !isEnum {
        match tag {
            Some((t, _)) => Some(t)
            None => None
        }
    } else {
        None
    }

    let defaultCrate = Path.fromIdent(Ident.new("serial", Span.callSite()))
    Ok(ContainerAttrs {
        nameSer: nameSer.unwrapOr(defaultName.clone()),
        nameDe: nameDe.unwrapOr(defaultName),
        renameAllSer,
        renameAllDe,
        renameAllFieldsSer,
        renameAllFieldsDe,
        denyUnknownFields,
        tag: tagType,
        serBound,
        deBound,
        defaultAttr,
        remote,
        transparent: transparent.isSome(),
        fromType: match fromType { Some((t, _)) => Some(t); None => None },
        tryFromType: match tryFromType { Some((t, _)) => Some(t); None => None },
        intoType,
        cratePath: cratePath.unwrapOr(defaultCrate),
        expecting,
        variantIdentifier: variantIdentifier.isSome(),
        fieldIdentifier: fieldIdentifier.isSome(),
        structTag
    })
}

/// Parses variant-level `@serial(…)` attributes.
public func parseVariantAttrs(variant: &Variant, container: &ContainerAttrs) -> Result<VariantAttrs> {
    let raw = unrawName(&variant.ident)
    var nameSer: Option<String> = None
    var nameDe: Option<String> = None
    var aliases: Vec<String> = Vec.new()
    var renameAllSer = container.renameAllFieldsSer
    var renameAllDe = container.renameAllFieldsDe
    var skipSerializing = false
    var skipDeserializing = false
    var serializeWith: Option<Path> = None
    var deserializeWith: Option<Path> = None
    var serBound: Option<Vec<WherePredicate>> = None
    var deBound: Option<Vec<WherePredicate>> = None
    var borrow: Option<Vec<String>> = None
    var other: Option<Span> = None
    var untagged = false

    for attr in variant.attrs.iter() {
        if !attr.path().isIdent("serial") {
            continue
        }
        attr.parseNestedMeta(func(meta) {
            if meta.path.isIdent("rename") {
                let (s, d) = parseSerDeStr(meta, "rename")?
                if let Some((v, _)) = s { nameSer = Some(v) }
                if let Some((v, _)) = d { nameDe = Some(v) }
                Ok(())
            } else if meta.path.isIdent("alias") {
                let s = parseLitStr(meta)?
                aliases.push(s.value())
                Ok(())
            } else if meta.path.isIdent("renameAll") {
                let (s, d) = parseSerDeStr(meta, "renameAll")?
                if let Some((v, sp)) = s { renameAllSer = parseRenameRuleChecked(v.asStr(), sp)? }
                if let Some((v, sp)) = d { renameAllDe = parseRenameRuleChecked(v.asStr(), sp)? }
                Ok(())
            } else if meta.path.isIdent("skip") {
                skipSerializing = true
                skipDeserializing = true
                Ok(())
            } else if meta.path.isIdent("skipSerializing") {
                skipSerializing = true
                Ok(())
            } else if meta.path.isIdent("skipDeserializing") {
                skipDeserializing = true
                Ok(())
            } else if meta.path.isIdent("serializeWith") {
                serializeWith = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("deserializeWith") {
                deserializeWith = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("with") {
                let p = parsePathLit(meta)?
                serializeWith = Some(pathWithSuffix(&p, "serialize"))
                deserializeWith = Some(pathWithSuffix(&p, "deserialize"))
                Ok(())
            } else if meta.path.isIdent("bound") {
                let (s, d) = parseBoundAttr(meta)?
                if let Some(p) = s { serBound = Some(p) }
                if let Some(p) = d { deBound = Some(p) }
                Ok(())
            } else if meta.path.isIdent("borrow") {
                borrow = Some(parseBorrowAttr(meta)?)
                Ok(())
            } else if meta.path.isIdent("other") {
                other = Some(meta.path.span())
                Ok(())
            } else if meta.path.isIdent("untagged") {
                untagged = true
                Ok(())
            } else {
                Err(meta.error(format("unknown serial variant attribute `{}`", meta.path.toText()).asStr()))
            }
        })?
    }

    if let Some(sp) = other {
        let isUnit = match &variant.fields {
            Fields.Unit => true
            _ => false
        }
        if !isUnit {
            return Err(Error.new(sp, "`@serial(other)` may only be used on a unit variant"))
        }
    }

    Ok(VariantAttrs {
        nameSer: nameSer.unwrapOr(container.renameAllSer.applyToVariant(raw.asStr())),
        nameDe: nameDe.unwrapOr(container.renameAllDe.applyToVariant(raw.asStr())),
        aliases,
        renameAllSer,
        renameAllDe,
        skipSerializing,
        skipDeserializing,
        serializeWith,
        deserializeWith,
        serBound,
        deBound,
        borrow,
        other: other.isSome(),
        untagged
    })
}

/// Parses field-level `@serial(…)` attributes.
public func parseFieldAttrs(field: &Field, index: uint, renameAllSer: RenameRule, renameAllDe: RenameRule) -> Result<FieldAttrs> {
    let raw = match &field.ident {
        Some(id) => unrawName(id)
        None => index.toString()
    }
    var nameSer: Option<String> = None
    var nameDe: Option<String> = None
    var aliases: Vec<String> = Vec.new()
    var defaultAttr = DefaultAttr.None
    var hasDefault = false
    var flatten: Option<Span> = None
    var skipSerializing = false
    var skipDeserializing = false
    var skipSerializingIf: Option<Path> = None
    var serializeWith: Option<Path> = None
    var deserializeWith: Option<Path> = None
    var borrow: Option<Vec<String>> = None
    var serBound: Option<Vec<WherePredicate>> = None
    var deBound: Option<Vec<WherePredicate>> = None
    var getter: Option<Path> = None

    for attr in field.attrs.iter() {
        if !attr.path().isIdent("serial") {
            continue
        }
        attr.parseNestedMeta(func(meta) {
            if meta.path.isIdent("rename") {
                let (s, d) = parseSerDeStr(meta, "rename")?
                if let Some((v, _)) = s { nameSer = Some(v) }
                if let Some((v, _)) = d { nameDe = Some(v) }
                Ok(())
            } else if meta.path.isIdent("alias") {
                let s = parseLitStr(meta)?
                aliases.push(s.value())
                Ok(())
            } else if meta.path.isIdent("default") {
                if hasDefault {
                    return Err(meta.error("duplicate serial attribute `default`"))
                }
                hasDefault = true
                if meta.input.peekPunct("=") {
                    defaultAttr = DefaultAttr.Path(parsePathLit(meta)?)
                } else {
                    defaultAttr = DefaultAttr.Default
                }
                Ok(())
            } else if meta.path.isIdent("flatten") {
                flatten = Some(meta.path.span())
                Ok(())
            } else if meta.path.isIdent("skip") {
                skipSerializing = true
                skipDeserializing = true
                Ok(())
            } else if meta.path.isIdent("skipSerializing") {
                skipSerializing = true
                Ok(())
            } else if meta.path.isIdent("skipDeserializing") {
                skipDeserializing = true
                Ok(())
            } else if meta.path.isIdent("skipSerializingIf") {
                skipSerializingIf = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("serializeWith") {
                serializeWith = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("deserializeWith") {
                deserializeWith = Some(parsePathLit(meta)?)
                Ok(())
            } else if meta.path.isIdent("with") {
                let p = parsePathLit(meta)?
                serializeWith = Some(pathWithSuffix(&p, "serialize"))
                deserializeWith = Some(pathWithSuffix(&p, "deserialize"))
                Ok(())
            } else if meta.path.isIdent("borrow") {
                borrow = Some(parseBorrowAttr(meta)?)
                Ok(())
            } else if meta.path.isIdent("bound") {
                let (s, d) = parseBoundAttr(meta)?
                if let Some(p) = s { serBound = Some(p) }
                if let Some(p) = d { deBound = Some(p) }
                Ok(())
            } else if meta.path.isIdent("getter") {
                getter = Some(parsePathLit(meta)?)
                Ok(())
            } else {
                Err(meta.error(format("unknown serial field attribute `{}`", meta.path.toText()).asStr()))
            }
        })?
    }

    if let Some(sp) = flatten {
        if skipSerializing || skipDeserializing {
            return Err(Error.new(sp, "`@serial(flatten)` cannot be combined with `skip`"))
        }
        if nameSer.isSome() || nameDe.isSome() {
            return Err(Error.new(sp, "`@serial(flatten)` cannot be combined with `rename`"))
        }
        if hasDefault {
            return Err(Error.new(sp, "`@serial(flatten)` cannot be combined with `default`"))
        }
    }

    let defaultSer = match &field.ident {
        Some(_) => renameAllSer.applyToField(raw.asStr())
        None => raw.clone()
    }
    let defaultDe = match &field.ident {
        Some(_) => renameAllDe.applyToField(raw.asStr())
        None => raw
    }

    Ok(FieldAttrs {
        nameSer: nameSer.unwrapOr(defaultSer),
        nameDe: nameDe.unwrapOr(defaultDe),
        aliases,
        defaultAttr,
        flatten: flatten.isSome(),
        skipSerializing,
        skipDeserializing,
        skipSerializingIf,
        serializeWith,
        deserializeWith,
        borrow,
        serBound,
        deBound,
        getter
    })
}
