package serial_derive

import { Ident, Literal, Span, ToTokens, TokenStream } from "macros"
import { quote } from "quote"
import {
    Data, DataEnum, DataStruct, DeriveInput, Error, Field, Fields,
    GenericParam, Generics, Path, Result, Type, Variant, WhereClause,
    WherePredicate
} from "syntax"

/// Context passed through `Deserialize` code generation so inner `Visitor`s
/// and `DeserializeSeed` wrappers carry the container's generics cleanly.
struct DeCtx {
    cratePath: Path
    deLt: Ident
    origGenerics: Generics
    /// `<de, a, T, const N: uint>` for inner helper struct/impl declarations.
    helperParams: TokenStream
    /// `<de, a, T, N>` for inner helper struct type arguments.
    helperArgs: TokenStream
    /// `(&de (), &a (), T)` for `PhantomData`.
    phantomTy: TokenStream
    /// `where ...` clause for impls.
    whereTok: TokenStream
    /// Target type being constructed (e.g. `MyStruct<T>` or `RemotePath<T>`).
    targetTy: TokenStream
    /// Path prefix for constructing the target (`MyStruct` or `RemotePath`).
    constructPrefix: TokenStream
    /// Whether this is a `@serial(remote = "...")` derive.
    isRemote: bool
}

/// Expands `@derive(Deserialize)` for `input`.
public func expandDeserialize(input: &DeriveInput) -> Result<TokenStream> {
    let container = parseContainerAttrs(input)?
    let cratePath = &container.cratePath
    let ident = &input.ident
    let (_, tyGenerics, _) = input.generics.splitForImpl()
    let deLt = Ident.new(deLifetimeName(&input.generics).asStr(), Span.callSite())

    var extraBounds: Vec<WherePredicate> = Vec.new()
    var borrowedLifetimes: Vec<String> = Vec.new()

    match &input.data {
        Data.Struct(ds) => {
            let fields = fieldList(&ds.fields)
            for (i, f) in fields.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                if let Some(preds) = fa.deBound {
                    for p in preds.intoIter() { extraBounds.push(p) }
                }
                if !fa.skipDeserializing {
                    collectBorrowedField(f, &fa.borrow, &mut borrowedLifetimes)
                }
            }
        }
        Data.Enum(de) => {
            for v in de.variants.iter() {
                let va = parseVariantAttrs(v, &container)?
                if let Some(preds) = va.deBound {
                    for p in preds.intoIter() { extraBounds.push(p) }
                }
                if !va.skipDeserializing {
                    if let Some(lts) = &va.borrow {
                        if lts.isEmpty() {
                            for f in fieldList(&v.fields).iter() {
                                collectTypeLifetimes(&f.ty, &mut borrowedLifetimes)
                            }
                        } else {
                            for lt in lts.iter() {
                                if !borrowedLifetimes.iter().any(func(x) { *x == *lt }) {
                                    borrowedLifetimes.push(lt.clone())
                                }
                            }
                        }
                    }
                    let fields = fieldList(&v.fields)
                    for (i, f) in fields.iter().enumerate() {
                        let fa = parseFieldAttrs(f, i, va.renameAllSer, va.renameAllDe)?
                        if let Some(preds) = fa.deBound {
                            for p in preds.intoIter() { extraBounds.push(p) }
                        }
                        if !fa.skipDeserializing {
                            collectBorrowedField(f, &fa.borrow, &mut borrowedLifetimes)
                        }
                    }
                }
            }
        }
        Data.Union(u) => return Err(Error.new(u.unionToken, "serial does not support derive for unions"))
    }

    let deGenerics = buildDeGenerics(&input.generics, &container, &deLt, borrowedLifetimes.asSlice(), extraBounds.asSlice())
    let (implGenerics, _, wc) = deGenerics.splitForImpl()
    let whereTok = match wc {
        Some(w) if !w.predicates.isEmpty() => w.toTokenStream()
        _ => TokenStream.new()
    }
    let (helperParams, helperArgs, phantomTy) = visitorGenerics(&input.generics, &deLt)

    let (targetTy, constructPrefix) = match &container.remote {
        Some(remotePath) => (quote { #remotePath #tyGenerics }, quote { #remotePath })
        None => (quote { #ident #tyGenerics }, quote { #ident })
    }

    let ctx = DeCtx {
        cratePath: cratePath.clone(),
        deLt: deLt.clone(),
        origGenerics: input.generics.clone(),
        helperParams,
        helperArgs,
        phantomTy,
        whereTok: whereTok.clone(),
        targetTy: targetTy.clone(),
        constructPrefix,
        isRemote: container.remote.isSome()
    }

    let body = if let Some(fromTy) = &container.fromType {
        quote {
            let __vsc_from: #fromTy = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
            Ok(From.from(__vsc_from))
        }
    } else if let Some(tryFromTy) = &container.tryFromType {
        quote {
            let __vsc_from: #tryFromTy = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
            #cratePath.private.fromTryError(TryFrom.tryFrom(__vsc_from))
        }
    } else if container.transparent {
        match &input.data {
            Data.Struct(ds) => deserializeTransparent(&ctx, ds, &container)?
            _ => return Err(Error.new(input.ident.span(), "`@serial(transparent)` cannot be used on enums"))
        }
    } else if container.variantIdentifier || container.fieldIdentifier {
        match &input.data {
            Data.Enum(de) => deserializeIdentifierEnum(&ctx, de, &container)?
            _ => return Err(Error.new(input.ident.span(), "identifier derive requires an enum"))
        }
    } else {
        match &input.data {
            Data.Struct(ds) => deserializeStruct(&ctx, ds, &container)?
            Data.Enum(de) => deserializeEnum(&ctx, de, &container)?
            Data.Union(u) => return Err(Error.new(u.unionToken, "serial does not support derive for unions"))
        }
    }

    if container.remote.isSome() {
        Ok(quote {
            implement #implGenerics #ident #tyGenerics #whereTok {
                public func deserialize<__VscD: #cratePath.Deserializer<#deLt>>(__vsc_deserializer: __VscD) -> Result<#targetTy, __VscD.Error> {
                    #body
                }
            }
        })
    } else {
        Ok(quote {
            implement #implGenerics #cratePath.Deserialize<#deLt> for #ident #tyGenerics #whereTok {
                func deserialize<__VscD: #cratePath.Deserializer<#deLt>>(__vsc_deserializer: __VscD) -> Result<#targetTy, __VscD.Error> {
                    #body
                }
            }
        })
    }
}

func collectBorrowedField(field: &Field, borrowAttr: &Option<Vec<String>>, out: &mut Vec<String>) {
    match borrowAttr {
        Some(lts) => {
            if lts.isEmpty() {
                collectTypeLifetimes(&field.ty, out)
            } else {
                for lt in lts.iter() {
                    if !out.iter().any(func(x) { *x == *lt }) {
                        out.push(lt.clone())
                    }
                }
            }
        }
        None => autoBorrowedLifetimes(&field.ty, out)
    }
}

/// Expression to construct the default value of a skipped or missing field.
func defaultExpr(cratePath: &Path, fieldDefault: &DefaultAttr, containerDefault: &DefaultAttr, fieldName: &string, isOptionField: bool) -> TokenStream {
    match fieldDefault {
        DefaultAttr.Path(p) => quote { #p() }
        DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
        DefaultAttr.None => match containerDefault {
            DefaultAttr.Path(p) => {
                // Container default handled separately for named structs; for tuple/skipped, use Default.
                let _ = p
                quote { #cratePath.private.defaultValue() }
            }
            DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
            DefaultAttr.None => {
                let _ = isOptionField
                let nameLit = Literal.string(fieldName)
                quote { #cratePath.private.missingField(#nameLit)? }
            }
        }
    }
}

/// Generates a `DeserializeSeed` wrapper for a field with `@serial(deserializeWith = ...)`.
func makeDeWithSeed(ctx: &DeCtx, seedIdent: &Ident, fieldTy: &Type, funcPath: &Path) -> (TokenStream, TokenStream) {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let def = quote {
        struct #seedIdent #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.DeserializeSeed<#deLt> for #seedIdent #ha #wc {
            type Value = #fieldTy
            func deserialize<__VscD2: #cratePath.Deserializer<#deLt>>(self, __d: __VscD2) -> Result<#fieldTy, __VscD2.Error> {
                #funcPath(__d)
            }
        }
    }
    let expr = quote { #seedIdent { marker: core.marker.PhantomData } }
    (def, expr)
}

func deserializeTransparent(ctx: &DeCtx, ds: &DataStruct, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let prefix = &ctx.constructPrefix
    let fields = fieldList(&ds.fields)
    var parsed: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
    var activeIdx: Option<uint> = None
    for (i, f) in fields.iter().enumerate() {
        let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
        if !fa.skipDeserializing {
            if activeIdx.isSome() {
                return Err(Error.new(ds.structToken, "transparent structs must have exactly one non-skipped field"))
            }
            activeIdx = Some(i)
        }
        parsed.push((i, *f, fa))
    }
    let Some(only) = activeIdx else {
        return Err(Error.new(ds.structToken, "transparent structs must have exactly one non-skipped field"))
    }
    let (_, activeField, activeFa) = &parsed[only]
    let activeTy = &activeField.ty
    let readExpr = match &activeFa.deserializeWith {
        Some(p) => quote { #p(__vsc_deserializer)? }
        None => quote { #cratePath.Deserialize.deserialize(__vsc_deserializer)? }
    }
    match &ds.fields {
        Fields.Named(_) => {
            var inits: Vec<TokenStream> = Vec.new()
            for (i, f, fa) in parsed.iter() {
                let fid = f.ident.asRef().unwrap()
                if *i == only {
                    inits.push(quote { #fid: __vsc_inner })
                } else {
                    let def = defaultExpr(cratePath, &fa.defaultAttr, &DefaultAttr.Default, fa.nameDe.asStr(), false)
                    inits.push(quote { #fid: #def })
                }
            }
            Ok(quote {
                let __vsc_inner: #activeTy = #readExpr
                Ok(#prefix { #(#inits),* })
            })
        }
        Fields.Unnamed(_) => {
            var args: Vec<TokenStream> = Vec.new()
            for (i, _, fa) in parsed.iter() {
                if *i == only {
                    args.push(quote { __vsc_inner })
                } else {
                    let def = defaultExpr(cratePath, &fa.defaultAttr, &DefaultAttr.Default, fa.nameDe.asStr(), false)
                    args.push(def)
                }
            }
            Ok(quote {
                let __vsc_inner: #activeTy = #readExpr
                Ok(#prefix(#(#args),*))
            })
        }
        Fields.Unit => Err(Error.new(ds.structToken, "transparent structs must have exactly one non-skipped field"))
    }
}

func deserializeIdentifierEnum(ctx: &DeCtx, de: &DataEnum, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let prefix = &ctx.constructPrefix

    let expectStr = match &container.expecting {
        Some(s) => s.clone()
        None => if container.variantIdentifier { "variant identifier".toString() } else { "field identifier".toString() }
    }
    let expectLit = Literal.string(expectStr.asStr())

    var strArms: Vec<TokenStream> = Vec.new()
    var u64Arms: Vec<TokenStream> = Vec.new()
    var names: Vec<Literal> = Vec.new()
    var fallbackVariant: Option<(Ident, bool)> = None
    var idx: uint64 = 0

    for v in de.variants.iter() {
        let va = parseVariantAttrs(v, container)?
        let vid = &v.ident
        if va.other {
            fallbackVariant = Some((vid.clone(), false))
            continue
        }
        match &v.fields {
            Fields.Unit => {
                if va.skipDeserializing { continue }
                let lit = Literal.string(va.nameDe.asStr())
                names.push(lit.clone())
                strArms.push(quote { #lit => Ok(#prefix.#vid) })
                for a in va.aliases.iter() {
                    let alit = Literal.string(a.asStr())
                    strArms.push(quote { #alit => Ok(#prefix.#vid) })
                }
                let idxLit = Literal.uint64Unsuffixed(idx)
                u64Arms.push(quote { #idxLit => Ok(#prefix.#vid) })
                idx += 1
            }
            Fields.Unnamed(u) if u.unnamed.len() == 1 => {
                fallbackVariant = Some((vid.clone(), true))
            }
            _ => return Err(Error.new(v.ident.span(), "identifier enum variants must be unit variants or a single-field fallback"))
        }
    }

    let strFallback = match &fallbackVariant {
        Some((vid, false)) => quote { _ => Ok(#prefix.#vid) }
        Some((vid, true)) => quote {
            __vsc_other => Ok(#prefix.#vid(#cratePath.Deserialize.deserialize(#cratePath.de.value.StrDeserializer.new(__vsc_other))?))
        }
        None => if container.variantIdentifier {
            quote { __vsc_other => Err(#cratePath.de.Error.unknownVariant(__vsc_other, &[#(#names),*])) }
        } else {
            quote { __vsc_other => Err(#cratePath.de.Error.unknownField(__vsc_other, &[#(#names),*])) }
        }
    }
    let u64Fallback = match &fallbackVariant {
        Some((vid, false)) => quote { _ => Ok(#prefix.#vid) }
        Some((vid, true)) => quote {
            __vsc_other => Ok(#prefix.#vid(#cratePath.Deserialize.deserialize(#cratePath.de.value.U64Deserializer.new(__vsc_other))?))
        }
        None => {
            let msg = Literal.string(format("variant index 0 <= i < {idx}").asStr())
            quote { __vsc_other => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Unsigned(__vsc_other), &#msg)) }
        }
    }

    Ok(quote {
        struct __VscIdentVisitor #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.Visitor<#deLt> for __VscIdentVisitor #ha #wc {
            type Value = #targetTy
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr(#expectLit)
            }
            func visitU64<__VscE: #cratePath.de.Error>(self, __v: uint64) -> Result<#targetTy, __VscE> {
                match __v {
                    #(#u64Arms;)*
                    #u64Fallback
                }
            }
            func visitStr<__VscE: #cratePath.de.Error>(self, __v: &string) -> Result<#targetTy, __VscE> {
                match __v {
                    #(#strArms;)*
                    #strFallback
                }
            }
            func visitBytes<__VscE: #cratePath.de.Error>(self, __v: &[uint8]) -> Result<#targetTy, __VscE> {
                match str.fromUtf8(__v) {
                    Ok(__s) => self.visitStr(__s)
                    Err(_) => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Bytes(__v), &self))
                }
            }
        }
        #cratePath.Deserializer.deserializeIdentifier(__vsc_deserializer, __VscIdentVisitor { marker: core.marker.PhantomData })
    })
}

func deserializeStruct(ctx: &DeCtx, ds: &DataStruct, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let prefix = &ctx.constructPrefix
    let nameLit = Literal.string(container.nameDe.asStr())
    let expectStr = match &container.expecting {
        Some(s) => s.clone()
        None => format("struct {}", container.nameDe)
    }
    let expectLit = Literal.string(expectStr.asStr())

    match &ds.fields {
        Fields.Unit => Ok(quote {
            struct __VscVisitor #hp {
                marker: core.marker.PhantomData<#ph>
            }
            implement #hp #cratePath.de.Visitor<#deLt> for __VscVisitor #ha #wc {
                type Value = #targetTy
                func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                    __f.writeStr(#expectLit)
                }
                func visitUnit<__VscE: #cratePath.de.Error>(self) -> Result<#targetTy, __VscE> {
                    Ok(#prefix)
                }
            }
            #cratePath.Deserializer.deserializeUnitStruct(__vsc_deserializer, #nameLit, __VscVisitor { marker: core.marker.PhantomData })
        })
        Fields.Unnamed(u) => {
            var parsed: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
            var activeCount: uint = 0
            for (i, f) in u.unnamed.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                if !fa.skipDeserializing { activeCount += 1 }
                parsed.push((i, f, fa))
            }
            if parsed.len() == 1 && activeCount == 1 {
                let f = parsed[0].1
                let fa = &parsed[0].2
                let fty = &f.ty
                let readExpr = match &fa.deserializeWith {
                    Some(p) => quote { #p(__d)? }
                    None => quote { #cratePath.Deserialize.deserialize(__d)? }
                }
                return Ok(quote {
                    struct __VscVisitor #hp {
                        marker: core.marker.PhantomData<#ph>
                    }
                    implement #hp #cratePath.de.Visitor<#deLt> for __VscVisitor #ha #wc {
                        type Value = #targetTy
                        func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                            __f.writeStr(#expectLit)
                        }
                        func visitNewtypeStruct<__VscD2: #cratePath.Deserializer<#deLt>>(self, __d: __VscD2) -> Result<#targetTy, __VscD2.Error> {
                            let __v0: #fty = #readExpr
                            Ok(#prefix(__v0))
                        }
                        func visitSeq<__VscA: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA) -> Result<#targetTy, __VscA.Error> {
                            let __v0: #fty = match #cratePath.de.SeqAccess.nextElement(&mut __seq)? {
                                Some(__v) => __v
                                None => return Err(#cratePath.de.Error.invalidLength(0, &"tuple struct with 1 element"))
                            }
                            Ok(#prefix(__v0))
                        }
                    }
                    #cratePath.Deserializer.deserializeNewtypeStruct(__vsc_deserializer, #nameLit, __VscVisitor { marker: core.marker.PhantomData })
                })
            }
            let (seqBody, seedDefs) = deserializeTupleFieldsBody(ctx, &parsed, &prefix, container.nameDe.asStr(), &container.defaultAttr)
            let activeLit = Literal.uintUnsuffixed(activeCount)
            Ok(quote {
                #(#seedDefs;)*
                struct __VscVisitor #hp {
                    marker: core.marker.PhantomData<#ph>
                }
                implement #hp #cratePath.de.Visitor<#deLt> for __VscVisitor #ha #wc {
                    type Value = #targetTy
                    func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                        __f.writeStr(#expectLit)
                    }
                    func visitSeq<__VscA: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA) -> Result<#targetTy, __VscA.Error> {
                        #seqBody
                    }
                }
                #cratePath.Deserializer.deserializeTupleStruct(__vsc_deserializer, #nameLit, #activeLit, __VscVisitor { marker: core.marker.PhantomData })
            })
        }
        Fields.Named(n) => {
            var parsed: Vec<(uint, Field, FieldAttrs)> = Vec.new()
            for (i, f) in n.named.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                parsed.push((i, f.clone(), fa))
            }
            deserializeNamedFields(
                ctx,
                &parsed,
                &prefix,
                container.nameDe.asStr(),
                expectStr.asStr(),
                container.denyUnknownFields,
                &container.defaultAttr,
                true
            )
        }
    }
}

/// Generates the `visitSeq` body for tuple structs and tuple variants.
func deserializeTupleFieldsBody(
    ctx: &DeCtx,
    parsed: &[(uint, &Field, FieldAttrs)],
    constructPrefix: &TokenStream,
    ownerName: &string,
    containerDefault: &DefaultAttr
) -> (TokenStream, Vec<TokenStream>) {
    let cratePath = &ctx.cratePath
    var stmts: Vec<TokenStream> = Vec.new()
    var args: Vec<TokenStream> = Vec.new()
    var seedDefs: Vec<TokenStream> = Vec.new()
    var activeTotal: uint = 0
    for (_, _, fa) in parsed.iter() {
        if !fa.skipDeserializing { activeTotal += 1 }
    }
    let expMsg = Literal.string(format("tuple struct {ownerName} with {activeTotal} elements").asStr())
    var seqIdx: uint = 0
    for (i, f, fa) in parsed.iter() {
        let varId = Ident.new(format("__vsc_f_{i}").asStr(), Span.callSite())
        let fty = &f.ty
        args.push(quote { #varId })
        if fa.skipDeserializing {
            let def = defaultExpr(cratePath, &fa.defaultAttr, &DefaultAttr.Default, fa.nameDe.asStr(), false)
            stmts.push(quote { let #varId: #fty = #def })
            continue
        }
        let seqLit = Literal.uintUnsuffixed(seqIdx)
        seqIdx += 1
        let nextOpt = match &fa.deserializeWith {
            Some(p) => {
                let seedId = Ident.new(format("__VscSeqSeed_{i}").asStr(), Span.callSite())
                let (sdef, sexpr) = makeDeWithSeed(ctx, &seedId, fty, p)
                seedDefs.push(sdef)
                quote { #cratePath.de.SeqAccess.nextElementSeed(&mut __seq, #sexpr)? }
            }
            None => quote { #cratePath.de.SeqAccess.nextElement(&mut __seq)? }
        }
        let onNone = match &fa.defaultAttr {
            DefaultAttr.Path(p) => quote { #p() }
            DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
            DefaultAttr.None => match containerDefault {
                DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
                _ => quote { return Err(#cratePath.de.Error.invalidLength(#seqLit, &#expMsg)) }
            }
        }
        stmts.push(quote {
            let #varId: #fty = match #nextOpt {
                Some(__v) => __v
                None => #onNone
            }
        })
    }
    let body = quote {
        #(#stmts;)*
        Ok(#constructPrefix(#(#args),*))
    }
    (body, seedDefs)
}

/// Generates deserialization for a named struct (or a named enum variant when `wrapInCall == false`).
func deserializeNamedFields(
    ctx: &DeCtx,
    parsed: &[(uint, Field, FieldAttrs)],
    constructPrefix: &TokenStream,
    structName: &string,
    expectingStr: &string,
    denyUnknown: bool,
    containerDefault: &DefaultAttr,
    wrapInCall: bool
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let nameLit = Literal.string(structName)
    let expectLit = Literal.string(expectingStr)

    var hasFlatten = false
    for (_, _, fa) in parsed.iter() {
        if fa.flatten { hasFlatten = true }
    }

    if hasFlatten {
        return deserializeNamedFieldsFlattened(
            ctx, parsed, constructPrefix, expectingStr, denyUnknown, containerDefault, wrapInCall
        )
    }

    var fieldVariants: Vec<Ident> = Vec.new()
    var fieldNameLits: Vec<Literal> = Vec.new()
    var strArms: Vec<TokenStream> = Vec.new()
    var u64Arms: Vec<TokenStream> = Vec.new()
    var varDecls: Vec<TokenStream> = Vec.new()
    var mapArms: Vec<TokenStream> = Vec.new()
    var seqStmts: Vec<TokenStream> = Vec.new()
    var unwrapStmts: Vec<TokenStream> = Vec.new()
    var fieldInits: Vec<TokenStream> = Vec.new()
    var seqInits: Vec<TokenStream> = Vec.new()
    var seedDefs: Vec<TokenStream> = Vec.new()

    var activeCount: uint = 0
    for (_, _, fa) in parsed.iter() {
        if !fa.skipDeserializing { activeCount += 1 }
    }
    let seqExpLit = Literal.string(format("struct {structName} with {activeCount} elements").asStr())

    let useContainerDefault = match containerDefault {
        DefaultAttr.None => false
        _ => true
    }

    var activeIdx: uint64 = 0
    for (i, f, fa) in parsed.iter() {
        let fid = f.ident.asRef().unwrap()
        let fty = &f.ty
        let localVar = Ident.new(format("__vsc_f_{i}").asStr(), Span.callSite())

        if fa.skipDeserializing {
            let def = match &fa.defaultAttr {
                DefaultAttr.Path(p) => quote { #p() }
                DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
                DefaultAttr.None => if useContainerDefault {
                    quote { __vsc_default.#fid }
                } else {
                    quote { #cratePath.private.defaultValue() }
                }
            }
            fieldInits.push(quote { #fid: #def })
            seqInits.push(quote { #fid: #def })
            continue
        }

        let variantId = Ident.new(format("F{i}").asStr(), Span.callSite())
        let wireLit = Literal.string(fa.nameDe.asStr())
        fieldVariants.push(variantId.clone())
        fieldNameLits.push(wireLit.clone())

        strArms.push(quote { #wireLit => Ok(__VscField.#variantId) })
        for alias in fa.aliases.iter() {
            let alit = Literal.string(alias.asStr())
            strArms.push(quote { #alit => Ok(__VscField.#variantId) })
        }
        let u64Lit = Literal.uint64Unsuffixed(activeIdx)
        u64Arms.push(quote { #u64Lit => Ok(__VscField.#variantId) })

        varDecls.push(quote { var #localVar: Option<#fty> = None })

        let (mapRead, seqRead) = match &fa.deserializeWith {
            Some(p) => {
                let seedId = Ident.new(format("__VscFieldSeed_{i}").asStr(), Span.callSite())
                let (sdef, sexpr) = makeDeWithSeed(ctx, &seedId, fty, p)
                seedDefs.push(sdef)
                (
                    quote { #cratePath.de.MapAccess.nextValueSeed(&mut __map, #sexpr)? },
                    quote { #cratePath.de.SeqAccess.nextElementSeed(&mut __seq, #sexpr)? }
                )
            }
            None => (
                quote { #cratePath.de.MapAccess.nextValue(&mut __map)? },
                quote { #cratePath.de.SeqAccess.nextElement(&mut __seq)? }
            )
        }

        mapArms.push(quote {
            __VscField.#variantId => {
                if #localVar.isSome() {
                    return Err(#cratePath.de.Error.duplicateField(#wireLit))
                }
                #localVar = Some(#mapRead)
            }
        })

        let seqIdxLit = Literal.uintUnsuffixed(activeIdx as uint)
        let onSeqNone = match &fa.defaultAttr {
            DefaultAttr.Path(p) => quote { #p() }
            DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
            DefaultAttr.None => if useContainerDefault {
                quote { __vsc_default.#fid }
            } else {
                quote { return Err(#cratePath.de.Error.invalidLength(#seqIdxLit, &#seqExpLit)) }
            }
        }
        seqStmts.push(quote {
            let #localVar: #fty = match #seqRead {
                Some(__v) => __v
                None => #onSeqNone
            }
        })

        let onMapNone = match &fa.defaultAttr {
            DefaultAttr.Path(p) => quote { #p() }
            DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
            DefaultAttr.None => if useContainerDefault {
                quote { __vsc_default.#fid }
            } else if fa.deserializeWith.isSome() {
                quote { return Err(#cratePath.de.Error.missingField(#wireLit)) }
            } else {
                quote { #cratePath.private.missingField(#wireLit)? }
            }
        }
        unwrapStmts.push(quote {
            let #localVar: #fty = match #localVar {
                Some(__v) => __v
                None => #onMapNone
            }
        })

        fieldInits.push(quote { #fid: #localVar })
        seqInits.push(quote { #fid: #localVar })
        activeIdx += 1
    }

    let containerDefStmt = match containerDefault {
        DefaultAttr.Default => quote { let __vsc_default: #targetTy = #cratePath.private.defaultValue() }
        DefaultAttr.Path(p) => quote { let __vsc_default: #targetTy = #p() }
        DefaultAttr.None => TokenStream.new()
    }

    let ignoreVariant = if denyUnknown { TokenStream.new() } else { quote { Ignore } }
    let strFallback = if denyUnknown {
        quote { __vsc_u => Err(#cratePath.de.Error.unknownField(__vsc_u, &[#(#fieldNameLits),*])) }
    } else {
        quote { _ => Ok(__VscField.Ignore) }
    }
    let u64Fallback = if denyUnknown {
        let msg = Literal.string(format("field index 0 <= i < {activeIdx}").asStr())
        quote { __vsc_u => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Unsigned(__vsc_u), &#msg)) }
    } else {
        quote { _ => Ok(__VscField.Ignore) }
    }
    let ignoreArm = if denyUnknown {
        TokenStream.new()
    } else {
        quote {
            __VscField.Ignore => {
                let _: #cratePath.de.IgnoredAny = #cratePath.de.MapAccess.nextValue(&mut __map)?
            }
        }
    }

    let visitorDef = quote {
        #(#seedDefs;)*
        enum __VscField {
            #(#fieldVariants;)*
            #ignoreVariant
        }
        struct __VscFieldVisitor
        implement<#deLt> #cratePath.de.Visitor<#deLt> for __VscFieldVisitor {
            type Value = __VscField
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr("field identifier")
            }
            func visitU64<__VscE: #cratePath.de.Error>(self, __v: uint64) -> Result<__VscField, __VscE> {
                match __v {
                    #(#u64Arms;)*
                    #u64Fallback
                }
            }
            func visitStr<__VscE: #cratePath.de.Error>(self, __v: &string) -> Result<__VscField, __VscE> {
                match __v {
                    #(#strArms;)*
                    #strFallback
                }
            }
            func visitBytes<__VscE: #cratePath.de.Error>(self, __v: &[uint8]) -> Result<__VscField, __VscE> {
                match str.fromUtf8(__v) {
                    Ok(__s) => self.visitStr(__s)
                    Err(_) => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Bytes(__v), &self))
                }
            }
        }
        implement<#deLt> #cratePath.Deserialize<#deLt> for __VscField {
            func deserialize<__VscD2: #cratePath.Deserializer<#deLt>>(__d: __VscD2) -> Result<__VscField, __VscD2.Error> {
                #cratePath.Deserializer.deserializeIdentifier(__d, __VscFieldVisitor)
            }
        }
        struct __VscVisitor #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.Visitor<#deLt> for __VscVisitor #ha #wc {
            type Value = #targetTy
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr(#expectLit)
            }
            func visitSeq<__VscA: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA) -> Result<#targetTy, __VscA.Error> {
                #containerDefStmt
                #(#seqStmts;)*
                Ok(#constructPrefix { #(#seqInits),* })
            }
            func visitMap<__VscA: #cratePath.de.MapAccess<#deLt>>(self, var __map: __VscA) -> Result<#targetTy, __VscA.Error> {
                #(#varDecls;)*
                while let Some(__key) = #cratePath.de.MapAccess.nextKey(&mut __map)? {
                    let __key: __VscField = __key
                    match __key {
                        #(#mapArms;)*
                        #ignoreArm
                    }
                }
                #containerDefStmt
                #(#unwrapStmts;)*
                Ok(#constructPrefix { #(#fieldInits),* })
            }
        }
    }

    if wrapInCall {
        Ok(quote {
            #visitorDef
            #cratePath.Deserializer.deserializeStruct(__vsc_deserializer, #nameLit, &[#(#fieldNameLits),*], __VscVisitor { marker: core.marker.PhantomData })
        })
    } else {
        Ok(visitorDef)
    }
}

/// Named struct / struct variant deserialization when at least one field has `@serial(flatten)`.
func deserializeNamedFieldsFlattened(
    ctx: &DeCtx,
    parsed: &[(uint, Field, FieldAttrs)],
    constructPrefix: &TokenStream,
    expectingStr: &string,
    denyUnknown: bool,
    containerDefault: &DefaultAttr,
    wrapInCall: bool
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let expectLit = Literal.string(expectingStr)

    var varDecls: Vec<TokenStream> = Vec.new()
    var matchBranches: Vec<TokenStream> = Vec.new()
    var unwrapStmts: Vec<TokenStream> = Vec.new()
    var flattenStmts: Vec<TokenStream> = Vec.new()
    var fieldInits: Vec<TokenStream> = Vec.new()
    var seedDefs: Vec<TokenStream> = Vec.new()

    let useContainerDefault = match containerDefault {
        DefaultAttr.None => false
        _ => true
    }

    for (i, f, fa) in parsed.iter() {
        let fid = f.ident.asRef().unwrap()
        let fty = &f.ty
        let localVar = Ident.new(format("__vsc_f_{i}").asStr(), Span.callSite())

        if fa.skipDeserializing {
            let def = match &fa.defaultAttr {
                DefaultAttr.Path(p) => quote { #p() }
                DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
                DefaultAttr.None => if useContainerDefault {
                    quote { __vsc_default.#fid }
                } else {
                    quote { #cratePath.private.defaultValue() }
                }
            }
            fieldInits.push(quote { #fid: #def })
            continue
        }

        if fa.flatten {
            let deCall = match &fa.deserializeWith {
                Some(p) => quote { #p(#cratePath.private.FlatMapDeserializer.new(&mut __vsc_extra))? }
                None => quote { #cratePath.Deserialize.deserialize(#cratePath.private.FlatMapDeserializer.new(&mut __vsc_extra))? }
            }
            flattenStmts.push(quote {
                let #localVar: #fty = #deCall
            })
            fieldInits.push(quote { #fid: #localVar })
            continue
        }

        let wireLit = Literal.string(fa.nameDe.asStr())
        varDecls.push(quote { var #localVar: Option<#fty> = None })

        let mapRead = match &fa.deserializeWith {
            Some(p) => {
                let seedId = Ident.new(format("__VscFlatSeed_{i}").asStr(), Span.callSite())
                let (sdef, sexpr) = makeDeWithSeed(ctx, &seedId, fty, p)
                seedDefs.push(sdef)
                quote { #cratePath.de.MapAccess.nextValueSeed(&mut __map, #sexpr)? }
            }
            None => quote { #cratePath.de.MapAccess.nextValue(&mut __map)? }
        }

        var conds: Vec<TokenStream> = Vec.new()
        conds.push(quote { __s == #wireLit })
        for a in fa.aliases.iter() {
            let alit = Literal.string(a.asStr())
            conds.push(quote { __s == #alit })
        }
        var cond = conds[0].clone()
        var ci: uint = 1
        while ci < conds.len() {
            let next = &conds[ci]
            cond = quote { (#cond) || (#next) }
            ci += 1
        }
        matchBranches.push(quote {
            if !__matched && (#cond) {
                if #localVar.isSome() {
                    return Err(#cratePath.de.Error.duplicateField(#wireLit))
                }
                #localVar = Some(#mapRead)
                __matched = true
            }
        })

        let onMapNone = match &fa.defaultAttr {
            DefaultAttr.Path(p) => quote { #p() }
            DefaultAttr.Default => quote { #cratePath.private.defaultValue() }
            DefaultAttr.None => if useContainerDefault {
                quote { __vsc_default.#fid }
            } else if fa.deserializeWith.isSome() {
                quote { return Err(#cratePath.de.Error.missingField(#wireLit)) }
            } else {
                quote { #cratePath.private.missingField(#wireLit)? }
            }
        }
        unwrapStmts.push(quote {
            let #localVar: #fty = match #localVar {
                Some(__v) => __v
                None => #onMapNone
            }
        })
        fieldInits.push(quote { #fid: #localVar })
    }

    let containerDefStmt = match containerDefault {
        DefaultAttr.Default => quote { let __vsc_default: #targetTy = #cratePath.private.defaultValue() }
        DefaultAttr.Path(p) => quote { let __vsc_default: #targetTy = #p() }
        DefaultAttr.None => TokenStream.new()
    }

    let denyCheck = if denyUnknown {
        quote {
            for __slot in __vsc_extra.iter() {
                if let Some((__k, _)) = __slot {
                    match __k.asStr() {
                        Some(__ks) => return Err(#cratePath.de.Error.unknownField(__ks, &[]))
                        None => return Err(#cratePath.de.Error.custom("unknown field"))
                    }
                }
            }
        }
    } else {
        TokenStream.new()
    }

    let visitorDef = quote {
        #(#seedDefs;)*
        struct __VscVisitor #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.Visitor<#deLt> for __VscVisitor #ha #wc {
            type Value = #targetTy
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr(#expectLit)
            }
            func visitMap<__VscA: #cratePath.de.MapAccess<#deLt>>(self, var __map: __VscA) -> Result<#targetTy, __VscA.Error> {
                #(#varDecls;)*
                var __vsc_extra: Vec<Option<(#cratePath.private.Content<#deLt>, #cratePath.private.Content<#deLt>)>> = Vec.new()
                while let Some(__k) = #cratePath.de.MapAccess.nextKey(&mut __map)? {
                    let __k: #cratePath.private.Content<#deLt> = __k
                    var __matched = false
                    if let Some(__s) = __k.asStr() {
                        #(#matchBranches;)*
                    }
                    if !__matched {
                        let __v: #cratePath.private.Content<#deLt> = #cratePath.de.MapAccess.nextValue(&mut __map)?
                        __vsc_extra.push(Some((__k, __v)))
                    }
                }
                #containerDefStmt
                #(#unwrapStmts;)*
                #(#flattenStmts;)*
                #denyCheck
                Ok(#constructPrefix { #(#fieldInits),* })
            }
        }
    }

    if wrapInCall {
        Ok(quote {
            #visitorDef
            #cratePath.Deserializer.deserializeMap(__vsc_deserializer, __VscVisitor { marker: core.marker.PhantomData })
        })
    } else {
        Ok(visitorDef)
    }
}

/// Generates deserialization for an enum (all 4 tagging modes + per-variant untagged).
func deserializeEnum(ctx: &DeCtx, de: &DataEnum, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt

    if de.variants.isEmpty() {
        let msg = Literal.string(format("cannot deserialize empty enum {}", container.nameDe).asStr())
        return Ok(quote {
            Err(#cratePath.private.deCustomError(#msg))
        })
    }

    var parsedVariants: Vec<(uint, Variant, VariantAttrs)> = Vec.new()
    var hasPerVariantUntagged = false
    var otherCount: uint = 0
    for (i, v) in de.variants.iter().enumerate() {
        let va = parseVariantAttrs(v, container)?
        if va.untagged && !va.skipDeserializing {
            hasPerVariantUntagged = true
        }
        if va.other {
            otherCount += 1
            if otherCount > 1 {
                return Err(Error.new(v.ident.span(), "enum cannot have multiple `@serial(other)` variants"))
            }
        }
        parsedVariants.push((i, v.clone(), va))
    }

    match &container.tag {
        TagType.None => deserializeUntaggedEnum(ctx, &parsedVariants, container)
        TagType.External => {
            if hasPerVariantUntagged {
                deserializeMixedExternalEnum(ctx, &parsedVariants, container)
            } else {
                deserializeExternalEnum(ctx, &parsedVariants, container)
            }
        }
        TagType.Internal { tag } => deserializeInternalEnum(ctx, &parsedVariants, container, tag.asStr())
        TagType.Adjacent { tag, content } => deserializeAdjacentEnum(ctx, &parsedVariants, container, tag.asStr(), content.asStr())
    }
}

/// Generates the `__VscTag` enum and its `Deserialize` impl matching variant names + aliases + `@serial(other)`.
func makeTagEnum(
    cratePath: &Path,
    deLt: &Ident,
    variants: &[(uint, Variant, VariantAttrs)],
    allowUntaggedFallback: bool
) -> (TokenStream, Vec<Literal>, Option<uint>) {
    var tagIdents: Vec<Ident> = Vec.new()
    var wireNames: Vec<Literal> = Vec.new()
    var strArms: Vec<TokenStream> = Vec.new()
    var u64Arms: Vec<TokenStream> = Vec.new()
    var otherIdx: Option<uint> = None
    var idx: uint64 = 0

    for (i, _, va) in variants.iter() {
        if va.skipDeserializing || va.untagged { continue }
        if va.other {
            otherIdx = Some(*i)
            continue
        }
        let tid = Ident.new(format("V{i}").asStr(), Span.callSite())
        let lit = Literal.string(va.nameDe.asStr())
        tagIdents.push(tid.clone())
        wireNames.push(lit.clone())
        strArms.push(quote { #lit => Ok(__VscTag.#tid) })
        for a in va.aliases.iter() {
            let alit = Literal.string(a.asStr())
            strArms.push(quote { #alit => Ok(__VscTag.#tid) })
        }
        let u64Lit = Literal.uint64Unsuffixed(idx)
        u64Arms.push(quote { #u64Lit => Ok(__VscTag.#tid) })
        idx += 1
    }

    let extraVariant = if otherIdx.isSome() || allowUntaggedFallback {
        quote { Other }
    } else {
        TokenStream.new()
    }
    let strFallback = if otherIdx.isSome() || allowUntaggedFallback {
        quote { _ => Ok(__VscTag.Other) }
    } else {
        quote { __vsc_u => Err(#cratePath.de.Error.unknownVariant(__vsc_u, &[#(#wireNames),*])) }
    }
    let u64Fallback = if otherIdx.isSome() || allowUntaggedFallback {
        quote { _ => Ok(__VscTag.Other) }
    } else {
        let msg = Literal.string(format("variant index 0 <= i < {idx}").asStr())
        quote { __vsc_u => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Unsigned(__vsc_u), &#msg)) }
    }

    let def = quote {
        enum __VscTag {
            #(#tagIdents;)*
            #extraVariant
        }
        struct __VscTagVisitor
        implement<#deLt> #cratePath.de.Visitor<#deLt> for __VscTagVisitor {
            type Value = __VscTag
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr("variant identifier")
            }
            func visitU64<__VscE: #cratePath.de.Error>(self, __v: uint64) -> Result<__VscTag, __VscE> {
                match __v {
                    #(#u64Arms;)*
                    #u64Fallback
                }
            }
            func visitStr<__VscE: #cratePath.de.Error>(self, __v: &string) -> Result<__VscTag, __VscE> {
                match __v {
                    #(#strArms;)*
                    #strFallback
                }
            }
            func visitBytes<__VscE: #cratePath.de.Error>(self, __v: &[uint8]) -> Result<__VscTag, __VscE> {
                match str.fromUtf8(__v) {
                    Ok(__s) => self.visitStr(__s)
                    Err(_) => Err(#cratePath.de.Error.invalidValue(#cratePath.de.Unexpected.Bytes(__v), &self))
                }
            }
        }
        implement<#deLt> #cratePath.Deserialize<#deLt> for __VscTag {
            func deserialize<__VscD2: #cratePath.Deserializer<#deLt>>(__d: __VscD2) -> Result<__VscTag, __VscD2.Error> {
                #cratePath.Deserializer.deserializeIdentifier(__d, __VscTagVisitor)
            }
        }
    }
    (def, wireNames, otherIdx)
}

func deserializeExternalEnum(
    ctx: &DeCtx,
    variants: &[(uint, Variant, VariantAttrs)],
    container: &ContainerAttrs
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let prefix = &ctx.constructPrefix
    let enumNameLit = Literal.string(container.nameDe.asStr())
    let expectLit = Literal.string(match &container.expecting {
        Some(s) => s.clone()
        None => format("enum {}", container.nameDe)
    }.asStr())

    let (tagDef, wireNames, otherIdx) = makeTagEnum(cratePath, deLt, variants, false)

    var matchArms: Vec<TokenStream> = Vec.new()
    for (i, v, va) in variants.iter() {
        if va.skipDeserializing || va.other { continue }
        let tid = Ident.new(format("V{i}").asStr(), Span.callSite())
        let vid = &v.ident
        let varConstruct = quote { #prefix.#vid }

        let armBody = match &v.fields {
            Fields.Unit => quote {
                #cratePath.de.VariantAccess.unitVariant(__variant)?
                Ok(#varConstruct)
            }
            Fields.Unnamed(u) => {
                var parsed: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
                var activeCount: uint = 0
                for (fi, f) in u.unnamed.iter().enumerate() {
                    let fa = parseFieldAttrs(f, fi, va.renameAllSer, va.renameAllDe)?
                    if !fa.skipDeserializing { activeCount += 1 }
                    parsed.push((fi, f, fa))
                }
                if parsed.len() == 1 && activeCount == 1 {
                    let f = parsed[0].1
                    let fa = &parsed[0].2
                    let fty = &f.ty
                    let deWith = match &va.deserializeWith {
                        Some(p) => Some(p.clone())
                        None => fa.deserializeWith.clone()
                    }
                    match &deWith {
                        Some(p) => {
                            let seedId = Ident.new(format("__VscVarSeed_{i}").asStr(), Span.callSite())
                            let (sdef, sexpr) = makeDeWithSeed(ctx, &seedId, fty, p)
                            quote {
                                #sdef
                                let __v0: #fty = #cratePath.de.VariantAccess.newtypeVariantSeed(__variant, #sexpr)?
                                Ok(#varConstruct(__v0))
                            }
                        }
                        None => quote {
                            let __v0: #fty = #cratePath.de.VariantAccess.newtypeVariant(__variant)?
                            Ok(#varConstruct(__v0))
                        }
                    }
                } else {
                    let (seqBody, seedDefs) = deserializeTupleFieldsBody(ctx, &parsed, &varConstruct, va.nameDe.asStr(), &DefaultAttr.None)
                    let activeLit = Literal.uintUnsuffixed(activeCount)
                    let vExpect = Literal.string(format("tuple variant {}::{}", container.nameDe, va.nameDe).asStr())
                    quote {
                        #(#seedDefs;)*
                        struct __VscVarVisitor #hp { marker: core.marker.PhantomData<#ph> }
                        implement #hp #cratePath.de.Visitor<#deLt> for __VscVarVisitor #ha #wc {
                            type Value = #targetTy
                            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result { __f.writeStr(#vExpect) }
                            func visitSeq<__VscA2: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA2) -> Result<#targetTy, __VscA2.Error> {
                                #seqBody
                            }
                        }
                        #cratePath.de.VariantAccess.tupleVariant(__variant, #activeLit, __VscVarVisitor { marker: core.marker.PhantomData })
                    }
                }
            }
            Fields.Named(n) => {
                var parsed: Vec<(uint, Field, FieldAttrs)> = Vec.new()
                var fieldLits: Vec<Literal> = Vec.new()
                for (fi, f) in n.named.iter().enumerate() {
                    let fa = parseFieldAttrs(f, fi, va.renameAllSer, va.renameAllDe)?
                    if !fa.skipDeserializing && !fa.flatten {
                        fieldLits.push(Literal.string(fa.nameDe.asStr()))
                    }
                    parsed.push((fi, f.clone(), fa))
                }
                let vExpect = format("struct variant {}::{}", container.nameDe, va.nameDe)
                let vDef = deserializeNamedFields(
                    ctx, &parsed, &varConstruct, va.nameDe.asStr(), vExpect.asStr(),
                    container.denyUnknownFields, &DefaultAttr.None, false
                )?
                quote {
                    #vDef
                    #cratePath.de.VariantAccess.structVariant(__variant, &[#(#fieldLits),*], __VscVisitor { marker: core.marker.PhantomData })
                }
            }
        }
        matchArms.push(quote {
            __VscTag.#tid => { #armBody }
        })
    }

    if let Some(oi) = otherIdx {
        let vid = &variants[oi].1.ident
        matchArms.push(quote {
            __VscTag.Other => {
                #cratePath.de.VariantAccess.unitVariant(__variant)?
                Ok(#prefix.#vid)
            }
        })
    }

    Ok(quote {
        #tagDef
        struct __VscEnumVisitor #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.Visitor<#deLt> for __VscEnumVisitor #ha #wc {
            type Value = #targetTy
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr(#expectLit)
            }
            func visitEnum<__VscA: #cratePath.de.EnumAccess<#deLt>>(self, __data: __VscA) -> Result<#targetTy, __VscA.Error> {
                let (__tag, __variant): (__VscTag, _) = #cratePath.de.EnumAccess.variant(__data)?
                match __tag {
                    #(#matchArms;)*
                }
            }
        }
        #cratePath.Deserializer.deserializeEnum(__vsc_deserializer, #enumNameLit, &[#(#wireNames),*], __VscEnumVisitor { marker: core.marker.PhantomData })
    })
}

/// Externally tagged enum that ALSO has one or more `@serial(untagged)` variants.
func deserializeMixedExternalEnum(
    ctx: &DeCtx,
    variants: &[(uint, Variant, VariantAttrs)],
    container: &ContainerAttrs
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let targetTy = &ctx.targetTy

    var tagged: Vec<(uint, Variant, VariantAttrs)> = Vec.new()
    var untagged: Vec<(uint, Variant, VariantAttrs)> = Vec.new()
    for (i, v, va) in variants.iter() {
        if va.skipDeserializing { continue }
        if va.untagged {
            untagged.push((*i, v.clone(), va.clone()))
        } else {
            tagged.push((*i, v.clone(), va.clone()))
        }
    }

    let taggedAttempt = if !tagged.isEmpty() {
        let body = deserializeExternalEnum(ctx, &tagged, container)?
        quote {
            let __tryTagged: Result<#targetTy, __VscD.Error> = (func() -> Result<#targetTy, __VscD.Error> {
                let __vsc_deserializer: #cratePath.private.ContentDeserializer<#deLt, __VscD.Error> =
                    #cratePath.private.ContentDeserializer.new(__vsc_content.clone())
                #body
            })()
            if let Ok(__ok) = __tryTagged {
                return Ok(__ok)
            }
        }
    } else {
        TokenStream.new()
    }

    var untaggedAttempts: Vec<TokenStream> = Vec.new()
    for (i, v, va) in untagged.iter() {
        let tryBody = deserializeVariantFromContent(ctx, *i, v, va, container)?
        untaggedAttempts.push(quote {
            let __tryU: Result<#targetTy, __VscD.Error> = (func() -> Result<#targetTy, __VscD.Error> {
                let __vsc_deserializer: #cratePath.private.ContentDeserializer<#deLt, __VscD.Error> =
                    #cratePath.private.ContentDeserializer.new(__vsc_content.clone())
                #tryBody
            })()
            if let Ok(__ok) = __tryU {
                return Ok(__ok)
            }
        })
    }

    let errLit = Literal.string(format("data did not match any variant of enum {}", container.nameDe).asStr())
    Ok(quote {
        let __vsc_content: #cratePath.private.Content<#deLt> = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
        #taggedAttempt
        #(#untaggedAttempts;)*
        Err(#cratePath.private.deCustomError(#errLit))
    })
}

/// Deserializes a single variant from `__vsc_deserializer` (used by internal, adjacent, and untagged enums).
func deserializeVariantFromContent(
    ctx: &DeCtx,
    vi: uint,
    v: &Variant,
    va: &VariantAttrs,
    container: &ContainerAttrs
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let prefix = &ctx.constructPrefix
    let vid = &v.ident
    let varConstruct = quote { #prefix.#vid }

    match &v.fields {
        Fields.Unit => Ok(quote {
            let _: () = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
            Ok(#varConstruct)
        })
        Fields.Unnamed(u) => {
            var parsed: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
            var activeCount: uint = 0
            for (fi, f) in u.unnamed.iter().enumerate() {
                let fa = parseFieldAttrs(f, fi, va.renameAllSer, va.renameAllDe)?
                if !fa.skipDeserializing { activeCount += 1 }
                parsed.push((fi, f, fa))
            }
            if parsed.len() == 1 && activeCount == 1 {
                let f = parsed[0].1
                let fa = &parsed[0].2
                let fty = &f.ty
                let deWith = match &va.deserializeWith {
                    Some(p) => Some(p.clone())
                    None => fa.deserializeWith.clone()
                }
                return match &deWith {
                    Some(p) => Ok(quote {
                        let __v0: #fty = #p(__vsc_deserializer)?
                        Ok(#varConstruct(__v0))
                    })
                    None => Ok(quote {
                        let __v0: #fty = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
                        Ok(#varConstruct(__v0))
                    })
                }
            }
            let (seqBody, seedDefs) = deserializeTupleFieldsBody(ctx, &parsed, &varConstruct, va.nameDe.asStr(), &DefaultAttr.None)
            let activeLit = Literal.uintUnsuffixed(activeCount)
            let vExpect = Literal.string(format("tuple variant {}::{}", container.nameDe, va.nameDe).asStr())
            let _ = vi
            Ok(quote {
                #(#seedDefs;)*
                struct __VscVarVisitor #hp { marker: core.marker.PhantomData<#ph> }
                implement #hp #cratePath.de.Visitor<#deLt> for __VscVarVisitor #ha #wc {
                    type Value = #targetTy
                    func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result { __f.writeStr(#vExpect) }
                    func visitSeq<__VscA2: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA2) -> Result<#targetTy, __VscA2.Error> {
                        #seqBody
                    }
                }
                #cratePath.Deserializer.deserializeTuple(__vsc_deserializer, #activeLit, __VscVarVisitor { marker: core.marker.PhantomData })
            })
        }
        Fields.Named(n) => {
            var parsed: Vec<(uint, Field, FieldAttrs)> = Vec.new()
            for (fi, f) in n.named.iter().enumerate() {
                let fa = parseFieldAttrs(f, fi, va.renameAllSer, va.renameAllDe)?
                parsed.push((fi, f.clone(), fa))
            }
            let vExpect = format("struct variant {}::{}", container.nameDe, va.nameDe)
            deserializeNamedFields(
                ctx, &parsed, &varConstruct, va.nameDe.asStr(), vExpect.asStr(),
                container.denyUnknownFields, &DefaultAttr.None, true
            )
        }
    }
}

func deserializeInternalEnum(
    ctx: &DeCtx,
    variants: &[(uint, Variant, VariantAttrs)],
    container: &ContainerAttrs,
    tag: &string
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let prefix = &ctx.constructPrefix
    let tagLit = Literal.string(tag)
    let expectLit = Literal.string(match &container.expecting {
        Some(s) => s.clone()
        None => format("internally tagged enum {}", container.nameDe)
    }.asStr())

    let (tagDef, _, otherIdx) = makeTagEnum(cratePath, deLt, variants, false)

    var arms: Vec<TokenStream> = Vec.new()
    for (i, v, va) in variants.iter() {
        if va.skipDeserializing || va.other { continue }
        let tid = Ident.new(format("V{i}").asStr(), Span.callSite())
        let vid = &v.ident
        let armBody = match &v.fields {
            Fields.Unit => {
                if container.denyUnknownFields {
                    quote {
                        match __vsc_tagged.content {
                            #cratePath.private.Content.Map(__entries) if __entries.isEmpty() => Ok(#prefix.#vid)
                            _ => Err(#cratePath.private.deCustomError("unexpected field in unit variant"))
                        }
                    }
                } else {
                    quote { Ok(#prefix.#vid) }
                }
            }
            Fields.Unnamed(u) if u.unnamed.len() != 1 => {
                return Err(Error.new(v.ident.span(), "internally tagged enum cannot contain tuple variants"))
            }
            _ => {
                let body = deserializeVariantFromContent(ctx, *i, v, va, container)?
                quote {
                    let __vsc_deserializer: #cratePath.private.ContentDeserializer<#deLt, __VscD.Error> =
                        #cratePath.private.ContentDeserializer.new(__vsc_tagged.content)
                    #body
                }
            }
        }
        arms.push(quote { __VscTag.#tid => { #armBody } })
    }
    if let Some(oi) = otherIdx {
        let vid = &variants[oi].1.ident
        arms.push(quote { __VscTag.Other => Ok(#prefix.#vid) })
    }

    Ok(quote {
        #tagDef
        let __vsc_visitor: #cratePath.private.TaggedContentVisitor<#deLt, __VscTag> =
            #cratePath.private.TaggedContentVisitor.new(#tagLit, #expectLit)
        let __vsc_tagged = #cratePath.Deserializer.deserializeAny(__vsc_deserializer, __vsc_visitor)?
        match __vsc_tagged.tag {
            #(#arms;)*
        }
    })
}

func deserializeAdjacentEnum(
    ctx: &DeCtx,
    variants: &[(uint, Variant, VariantAttrs)],
    container: &ContainerAttrs,
    tag: &string,
    content: &string
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let hp = &ctx.helperParams
    let ha = &ctx.helperArgs
    let ph = &ctx.phantomTy
    let wc = &ctx.whereTok
    let targetTy = &ctx.targetTy
    let prefix = &ctx.constructPrefix
    let tagLit = Literal.string(tag)
    let contentLit = Literal.string(content)
    let denyLit = if container.denyUnknownFields { quote { true } } else { quote { false } }
    let expectLit = Literal.string(match &container.expecting {
        Some(s) => s.clone()
        None => format("adjacently tagged enum {}", container.nameDe)
    }.asStr())

    let (tagDef, _, otherIdx) = makeTagEnum(cratePath, deLt, variants, false)

    var withContentArms: Vec<TokenStream> = Vec.new()
    var withoutContentArms: Vec<TokenStream> = Vec.new()
    for (i, v, va) in variants.iter() {
        if va.skipDeserializing || va.other { continue }
        let tid = Ident.new(format("V{i}").asStr(), Span.callSite())
        let vid = &v.ident
        match &v.fields {
            Fields.Unit => {
                withContentArms.push(quote {
                    __VscTag.#tid => {
                        let __d: #cratePath.private.ContentDeserializer<#deLt, __VscA.Error> =
                            #cratePath.private.ContentDeserializer.new(__c)
                        let _: () = #cratePath.Deserialize.deserialize(__d)?
                        Ok(#prefix.#vid)
                    }
                })
                withoutContentArms.push(quote {
                    __VscTag.#tid => Ok(#prefix.#vid)
                })
            }
            _ => {
                let body = deserializeVariantFromContent(ctx, *i, v, va, container)?
                withContentArms.push(quote {
                    __VscTag.#tid => {
                        let __vsc_deserializer: #cratePath.private.ContentDeserializer<#deLt, __VscA.Error> =
                            #cratePath.private.ContentDeserializer.new(__c)
                        #body
                    }
                })
                withoutContentArms.push(quote {
                    __VscTag.#tid => Err(#cratePath.de.Error.missingField(#contentLit))
                })
            }
        }
    }
    if let Some(oi) = otherIdx {
        let vid = &variants[oi].1.ident
        withContentArms.push(quote { __VscTag.Other => Ok(#prefix.#vid) })
        withoutContentArms.push(quote { __VscTag.Other => Ok(#prefix.#vid) })
    }

    Ok(quote {
        #tagDef
        struct __VscAdjVisitor #hp {
            marker: core.marker.PhantomData<#ph>
        }
        implement #hp #cratePath.de.Visitor<#deLt> for __VscAdjVisitor #ha #wc {
            type Value = #targetTy
            func expecting(&self, __f: &mut fmt.Formatter) -> fmt.Result {
                __f.writeStr(#expectLit)
            }
            func visitMap<__VscA: #cratePath.de.MapAccess<#deLt>>(self, var __map: __VscA) -> Result<#targetTy, __VscA.Error> {
                var __tag: Option<__VscTag> = None
                var __content: Option<#cratePath.private.Content<#deLt>> = None
                while let Some(__field) = #cratePath.de.MapAccess.nextKeySeed(
                    &mut __map,
                    #cratePath.private.TagOrContentFieldVisitor.new(#tagLit, #contentLit, #denyLit)
                )? {
                    match __field {
                        #cratePath.private.TagOrContentField.Tag => {
                            if __tag.isSome() {
                                return Err(#cratePath.de.Error.duplicateField(#tagLit))
                            }
                            let __tv: __VscTag = #cratePath.de.MapAccess.nextValue(&mut __map)?
                            __tag = Some(__tv)
                        }
                        #cratePath.private.TagOrContentField.Content => {
                            if __content.isSome() {
                                return Err(#cratePath.de.Error.duplicateField(#contentLit))
                            }
                            let __c: #cratePath.private.Content<#deLt> = #cratePath.de.MapAccess.nextValue(&mut __map)?
                            __content = Some(__c)
                        }
                        #cratePath.private.TagOrContentField.Ignore => {
                            let _: #cratePath.de.IgnoredAny = #cratePath.de.MapAccess.nextValue(&mut __map)?
                        }
                    }
                }
                let __tag = match __tag {
                    Some(__t) => __t
                    None => return Err(#cratePath.de.Error.missingField(#tagLit))
                }
                match __content {
                    Some(__c) => match __tag {
                        #(#withContentArms;)*
                    }
                    None => match __tag {
                        #(#withoutContentArms;)*
                    }
                }
            }
            func visitSeq<__VscA: #cratePath.de.SeqAccess<#deLt>>(self, var __seq: __VscA) -> Result<#targetTy, __VscA.Error> {
                let __tag: __VscTag = match #cratePath.de.SeqAccess.nextElement(&mut __seq)? {
                    Some(__t) => __t
                    None => return Err(#cratePath.de.Error.invalidLength(0, &#expectLit))
                }
                let __content: Option<#cratePath.private.Content<#deLt>> = #cratePath.de.SeqAccess.nextElement(&mut __seq)?
                match __content {
                    Some(__c) => match __tag {
                        #(#withContentArms;)*
                    }
                    None => match __tag {
                        #(#withoutContentArms;)*
                    }
                }
            }
        }
        #cratePath.Deserializer.deserializeAny(__vsc_deserializer, __VscAdjVisitor { marker: core.marker.PhantomData })
    })
}

func deserializeUntaggedEnum(
    ctx: &DeCtx,
    variants: &[(uint, Variant, VariantAttrs)],
    container: &ContainerAttrs
) -> Result<TokenStream> {
    let cratePath = &ctx.cratePath
    let deLt = &ctx.deLt
    let targetTy = &ctx.targetTy

    var attempts: Vec<TokenStream> = Vec.new()
    for (i, v, va) in variants.iter() {
        if va.skipDeserializing { continue }
        let body = deserializeVariantFromContent(ctx, *i, v, va, container)?
        attempts.push(quote {
            let __tryV: Result<#targetTy, __VscD.Error> = (func() -> Result<#targetTy, __VscD.Error> {
                let __vsc_deserializer: #cratePath.private.ContentDeserializer<#deLt, __VscD.Error> =
                    #cratePath.private.ContentDeserializer.new(__vsc_content.clone())
                #body
            })()
            if let Ok(__ok) = __tryV {
                return Ok(__ok)
            }
        })
    }

    let errLit = Literal.string(match &container.expecting {
        Some(s) => s.clone()
        None => format("data did not match any variant of enum {}", container.nameDe)
    }.asStr())

    Ok(quote {
        let __vsc_content: #cratePath.private.Content<#deLt> = #cratePath.Deserialize.deserialize(__vsc_deserializer)?
        #(#attempts;)*
        Err(#cratePath.private.deCustomError(#errLit))
    })
}
