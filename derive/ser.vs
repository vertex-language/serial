package serial_derive

import { Ident, Literal, Span, ToTokens, TokenStream } from "macros"
import { quote } from "quote"
import {
    Data, DataEnum, DataStruct, DeriveInput, Error, Field, Fields,
    GenericParam, Generics, Path, Result, Type, Variant, WherePredicate
} from "syntax"

/// Context for `Serialize` codegen so inner wrapper structs carry outer generics cleanly.
struct SerCtx {
    cratePath: Path
    /// `<vscSerA, a, T, const N: uint>`
    wrapParams: TokenStream
    /// `<vscSerA, a, T, N>`
    wrapArgs: TokenStream
    /// `(&vscSerA (), &a (), T)`
    wrapPhantom: TokenStream
    /// `where ...`
    whereTok: TokenStream
}

func makeSerCtx(orig: &Generics, cratePath: &Path, whereTok: TokenStream) -> SerCtx {
    var params: Vec<TokenStream> = Vec.new()
    var args: Vec<TokenStream> = Vec.new()
    var ph: Vec<TokenStream> = Vec.new()
    params.push(quote { vscSerA })
    args.push(quote { vscSerA })
    ph.push(quote { &vscSerA () })
    for p in orig.params.iter() {
        match p {
            GenericParam.Lifetime(lp) => {
                let lt = &lp.lifetime
                params.push(quote { #lt })
                args.push(quote { #lt })
                ph.push(quote { &#lt () })
            }
            GenericParam.Type(tp) => {
                let id = &tp.ident
                params.push(quote { #id })
                args.push(quote { #id })
                ph.push(quote { #id })
            }
            GenericParam.Const(cp) => {
                let id = &cp.ident
                let ty = &cp.ty
                params.push(quote { const #id: #ty })
                args.push(quote { #id })
            }
        }
    }
    SerCtx {
        cratePath: cratePath.clone(),
        wrapParams: quote { <#(#params),*> },
        wrapArgs: quote { <#(#args),*> },
        wrapPhantom: quote { (#(#ph,)*) },
        whereTok
    }
}

/// Expands `@derive(Serialize)` for `input`.
public func expandSerialize(input: &DeriveInput) -> Result<TokenStream> {
    let container = parseContainerAttrs(input)?
    let cratePath = &container.cratePath
    let ident = &input.ident
    let (_, tyGenerics, _) = input.generics.splitForImpl()

    var extraBounds: Vec<WherePredicate> = Vec.new()
    match &input.data {
        Data.Struct(ds) => {
            let fields = fieldList(&ds.fields)
            for (i, f) in fields.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                if let Some(preds) = fa.serBound {
                    for p in preds.intoIter() { extraBounds.push(p) }
                }
            }
        }
        Data.Enum(de) => {
            for v in de.variants.iter() {
                let va = parseVariantAttrs(v, &container)?
                if let Some(preds) = va.serBound {
                    for p in preds.intoIter() { extraBounds.push(p) }
                }
                let fields = fieldList(&v.fields)
                for (i, f) in fields.iter().enumerate() {
                    let fa = parseFieldAttrs(f, i, va.renameAllSer, va.renameAllDe)?
                    if let Some(preds) = fa.serBound {
                        for p in preds.intoIter() { extraBounds.push(p) }
                    }
                }
            }
        }
        Data.Union(u) => return Err(Error.new(u.unionToken, "serial does not support derive for unions"))
    }

    let serGenerics = buildSerGenerics(&input.generics, &container, extraBounds.asSlice())
    let (implGenerics, _, wc) = serGenerics.splitForImpl()
    let whereTok = match wc {
        Some(w) if !w.predicates.isEmpty() => w.toTokenStream()
        _ => TokenStream.new()
    }

    let targetTy: TokenStream = match &container.remote {
        Some(remotePath) => quote { #remotePath #tyGenerics }
        None => quote { #ident #tyGenerics }
    }

    let sctx = makeSerCtx(&input.generics, cratePath, whereTok.clone())

    let body = if let Some(intoTy) = &container.intoType {
        quote {
            let converted: #intoTy = From.from((*__vsc_self).clone())
            #cratePath.Serialize.serialize(&converted, __vsc_serializer)
        }
    } else if container.transparent {
        match &input.data {
            Data.Struct(ds) => serializeTransparent(ds, &container)?
            _ => return Err(Error.new(input.ident.span(), "`@serial(transparent)` cannot be used on enums"))
        }
    } else {
        match &input.data {
            Data.Struct(ds) => serializeStruct(&sctx, ds, &container)?
            Data.Enum(de) => serializeEnum(&sctx, input, de, &container)?
            Data.Union(u) => return Err(Error.new(u.unionToken, "serial does not support derive for unions"))
        }
    }

    if container.remote.isSome() {
        Ok(quote {
            implement #implGenerics #ident #tyGenerics #whereTok {
                public func serialize<__VscS: #cratePath.Serializer>(__vsc_self: &#targetTy, __vsc_serializer: __VscS) -> Result<__VscS.Ok, __VscS.Error> {
                    #body
                }
            }
        })
    } else {
        Ok(quote {
            implement #implGenerics #cratePath.Serialize for #ident #tyGenerics #whereTok {
                func serialize<__VscS: #cratePath.Serializer>(&self, __vsc_serializer: __VscS) -> Result<__VscS.Ok, __VscS.Error> {
                    let __vsc_self = self
                    #body
                }
            }
        })
    }
}

func fieldList(fields: &Fields) -> Vec<&Field> {
    var out: Vec<&Field> = Vec.new()
    match fields {
        Fields.Named(n) => {
            for f in n.named.iter() { out.push(f) }
        }
        Fields.Unnamed(u) => {
            for f in u.unnamed.iter() { out.push(f) }
        }
        Fields.Unit => {}
    }
    out
}

/// Expression yielding a reference to field `i` of `__vsc_self` (or via `@serial(getter)`).
func structFieldRef(field: &Field, index: uint, fa: &FieldAttrs) -> (TokenStream, TokenStream) {
    if let Some(getter) = &fa.getter {
        let bind = Ident.new(format("__vsc_g_{index}").asStr(), Span.callSite())
        let setup = quote { let #bind = #getter(__vsc_self) }
        return (setup, quote { &#bind })
    }
    match &field.ident {
        Some(id) => (TokenStream.new(), quote { &__vsc_self.#id })
        None => {
            let idx = Literal.plain(index.toString())
            (TokenStream.new(), quote { &__vsc_self.#idx })
        }
    }
}

/// Wraps a field value expression if `@serial(serializeWith = ...)` is present.
func wrapSerializeWith(sctx: &SerCtx, valRef: TokenStream, ty: &Type, serWith: &Option<Path>, idx: uint) -> (TokenStream, TokenStream) {
    let cratePath = &sctx.cratePath
    let wp = &sctx.wrapParams
    let wa = &sctx.wrapArgs
    let ph = &sctx.wrapPhantom
    let wc = &sctx.whereTok
    match serWith {
        Some(funcPath) => {
            let helper = Ident.new(format("__VscSerWith_{idx}").asStr(), Span.callSite())
            let def = quote {
                struct #helper #wp {
                    value: &vscSerA #ty
                    marker: core.marker.PhantomData<#ph>
                }
                implement #wp #cratePath.Serialize for #helper #wa #wc {
                    func serialize<__VscS2: #cratePath.Serializer>(&self, __s: __VscS2) -> Result<__VscS2.Ok, __VscS2.Error> {
                        #funcPath(self.value, __s)
                    }
                }
            }
            let expr = quote { &#helper { value: #valRef, marker: core.marker.PhantomData } }
            (def, expr)
        }
        None => (TokenStream.new(), valRef)
    }
}

func serializeTransparent(ds: &DataStruct, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &container.cratePath
    let fields = fieldList(&ds.fields)
    var kept: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
    for (i, f) in fields.iter().enumerate() {
        let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
        if !fa.skipSerializing {
            kept.push((i, *f, fa))
        }
    }
    if kept.len() != 1 {
        return Err(Error.new(ds.structToken, "transparent structs must have exactly one non-skipped field"))
    }
    let (idx, field, fa) = &kept[0]
    let (setup, valRef) = structFieldRef(*field, *idx, fa)
    match &fa.serializeWith {
        Some(funcPath) => Ok(quote {
            #setup
            #funcPath(#valRef, __vsc_serializer)
        })
        None => Ok(quote {
            #setup
            #cratePath.Serialize.serialize(#valRef, __vsc_serializer)
        })
    }
}

func serializeStruct(sctx: &SerCtx, ds: &DataStruct, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &container.cratePath
    let nameLit = Literal.string(container.nameSer.asStr())

    match &ds.fields {
        Fields.Unit => {
            if let Some(tag) = &container.structTag {
                let tagLit = Literal.string(tag.asStr())
                return Ok(quote {
                    var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #nameLit, 1)?
                    #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #nameLit)?
                    #cratePath.ser.SerializeStruct.end(__vsc_state)
                })
            }
            Ok(quote {
                #cratePath.Serializer.serializeUnitStruct(__vsc_serializer, #nameLit)
            })
        }
        Fields.Unnamed(u) => {
            var active: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
            for (i, f) in u.unnamed.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                if !fa.skipSerializing {
                    active.push((i, f, fa))
                }
            }
            if active.len() == 1 && u.unnamed.len() == 1 && active[0].2.skipSerializingIf.isNone() {
                let (idx, field, fa) = &active[0]
                let (setup, valRef) = structFieldRef(*field, *idx, fa)
                let (wDef, wExpr) = wrapSerializeWith(sctx, valRef, &field.ty, &fa.serializeWith, *idx)
                return Ok(quote {
                    #wDef
                    #setup
                    #cratePath.Serializer.serializeNewtypeStruct(__vsc_serializer, #nameLit, #wExpr)
                })
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            for (idx, field, fa) in active.iter() {
                let (setup, valRef) = structFieldRef(*field, *idx, fa)
                let (wDef, wExpr) = wrapSerializeWith(sctx, valRef.clone(), &field.ty, &fa.serializeWith, *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#valRef) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        #setup
                        if !#skipFn(#valRef) {
                            #cratePath.ser.SerializeTupleStruct.serializeField(&mut __vsc_state, #wExpr)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #setup
                        #cratePath.ser.SerializeTupleStruct.serializeField(&mut __vsc_state, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeTupleStruct(__vsc_serializer, #nameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeTupleStruct.end(__vsc_state)
            })
        }
        Fields.Named(n) => {
            var parsed: Vec<(uint, &Field, FieldAttrs)> = Vec.new()
            var hasFlatten = false
            for (i, f) in n.named.iter().enumerate() {
                let fa = parseFieldAttrs(f, i, container.renameAllSer, container.renameAllDe)?
                if fa.flatten {
                    hasFlatten = true
                }
                parsed.push((i, f, fa))
            }

            if hasFlatten {
                var defs: Vec<TokenStream> = Vec.new()
                var stmts: Vec<TokenStream> = Vec.new()
                if let Some(tag) = &container.structTag {
                    let tagLit = Literal.string(tag.asStr())
                    stmts.push(quote {
                        #cratePath.ser.SerializeMap.serializeEntry(&mut __vsc_state, #tagLit, #nameLit)?
                    })
                }
                for (idx, field, fa) in parsed.iter() {
                    if fa.skipSerializing {
                        continue
                    }
                    let (setup, valRef) = structFieldRef(*field, *idx, fa)
                    let (wDef, wExpr) = wrapSerializeWith(sctx, valRef.clone(), &field.ty, &fa.serializeWith, *idx)
                    defs.push(wDef)
                    if fa.flatten {
                        let call = quote {
                            #cratePath.Serialize.serialize(#wExpr, #cratePath.private.FlatMapSerializer { map: &mut __vsc_state })?
                        }
                        if let Some(skipFn) = &fa.skipSerializingIf {
                            stmts.push(quote {
                                #setup
                                if !#skipFn(#valRef) { #call }
                            })
                        } else {
                            stmts.push(quote {
                                #setup
                                #call
                            })
                        }
                    } else {
                        let keyLit = Literal.string(fa.nameSer.asStr())
                        let call = quote {
                            #cratePath.ser.SerializeMap.serializeEntry(&mut __vsc_state, #keyLit, #wExpr)?
                        }
                        if let Some(skipFn) = &fa.skipSerializingIf {
                            stmts.push(quote {
                                #setup
                                if !#skipFn(#valRef) { #call }
                            })
                        } else {
                            stmts.push(quote {
                                #setup
                                #call
                            })
                        }
                    }
                }
                return Ok(quote {
                    #(#defs;)*
                    var __vsc_state = #cratePath.Serializer.serializeMap(__vsc_serializer, None)?
                    #(#stmts;)*
                    #cratePath.ser.SerializeMap.end(__vsc_state)
                })
            }

            var lenExprs: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            if let Some(tag) = &container.structTag {
                let tagLit = Literal.string(tag.asStr())
                lenExprs.push(quote { 1 as uint })
                stmts.push(quote {
                    #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #nameLit)?
                })
            }
            for (idx, field, fa) in parsed.iter() {
                if fa.skipSerializing {
                    continue
                }
                let keyLit = Literal.string(fa.nameSer.asStr())
                let (setup, valRef) = structFieldRef(*field, *idx, fa)
                let (wDef, wExpr) = wrapSerializeWith(sctx, valRef.clone(), &field.ty, &fa.serializeWith, *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#valRef) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        #setup
                        if !#skipFn(#valRef) {
                            #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                        } else {
                            #cratePath.ser.SerializeStruct.skipField(&mut __vsc_state, #keyLit)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #setup
                        #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #nameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeStruct.end(__vsc_state)
            })
        }
    }
}

func serializeEnum(sctx: &SerCtx, input: &DeriveInput, de: &DataEnum, container: &ContainerAttrs) -> Result<TokenStream> {
    let cratePath = &container.cratePath
    let enumIdent = match &container.remote {
        Some(p) => quote { #p }
        None => {
            let id = &input.ident
            quote { #id }
        }
    }
    let enumNameLit = Literal.string(container.nameSer.asStr())

    if de.variants.isEmpty() {
        return Ok(quote {
            match *__vsc_self {}
        })
    }

    var arms: Vec<TokenStream> = Vec.new()
    var variantIndex: uint32 = 0
    for (vi, v) in de.variants.iter().enumerate() {
        let va = parseVariantAttrs(v, container)?
        let varNameLit = Literal.string(va.nameSer.asStr())
        let varIdxLit = Literal.uint32Unsuffixed(variantIndex)
        variantIndex += 1

        let (pat, bindings, parsedFields) = enumVariantPattern(&enumIdent, v, &va)?

        if va.skipSerializing {
            let msg = Literal.string(format("the enum variant {}::{} cannot be serialized", container.nameSer, va.nameSer).asStr())
            arms.push(quote {
                #pat => Err(#cratePath.private.serCustomError(#msg))
            })
            continue
        }

        let effectiveTag = if va.untagged { TagType.None } else { container.tag.clone() }
        let armBody = match &effectiveTag {
            TagType.External => serializeExternalVariant(
                sctx, &enumNameLit, &varIdxLit, &varNameLit, v, &va, &bindings, &parsedFields, vi
            )?
            TagType.Internal { tag } => serializeInternalVariant(
                sctx, tag.asStr(), &varNameLit, v, &va, &bindings, &parsedFields, vi
            )?
            TagType.Adjacent { tag, content } => serializeAdjacentVariant(
                sctx, tag.asStr(), content.asStr(), &enumNameLit, &varNameLit, v, &va, &bindings, &parsedFields, vi
            )?
            TagType.None => serializeUntaggedVariant(
                sctx, &varNameLit, v, &va, &bindings, &parsedFields, vi
            )?
        }

        arms.push(quote {
            #pat => { #armBody }
        })
    }

    Ok(quote {
        match __vsc_self {
            #(#arms;)*
        }
    })
}

/// Builds a match pattern binding every field of variant `v` to `__vsc_f_0`, `__vsc_f_1`, ...
func enumVariantPattern(
    enumIdent: &TokenStream,
    v: &Variant,
    va: &VariantAttrs
) -> Result<(TokenStream, Vec<Ident>, Vec<(uint, Field, FieldAttrs)>)> {
    let varIdent = &v.ident
    var bindings: Vec<Ident> = Vec.new()
    var parsed: Vec<(uint, Field, FieldAttrs)> = Vec.new()
    match &v.fields {
        Fields.Unit => Ok((quote { #enumIdent.#varIdent }, bindings, parsed))
        Fields.Unnamed(u) => {
            for (i, f) in u.unnamed.iter().enumerate() {
                let b = Ident.new(format("__vsc_f_{i}").asStr(), Span.callSite())
                let fa = parseFieldAttrs(f, i, va.renameAllSer, va.renameAllDe)?
                bindings.push(b)
                parsed.push((i, f.clone(), fa))
            }
            Ok((quote { #enumIdent.#varIdent(#(#bindings),*) }, bindings, parsed))
        }
        Fields.Named(n) => {
            var fieldPats: Vec<TokenStream> = Vec.new()
            for (i, f) in n.named.iter().enumerate() {
                let fid = f.ident.asRef().unwrap()
                let b = Ident.new(format("__vsc_f_{i}").asStr(), Span.callSite())
                let fa = parseFieldAttrs(f, i, va.renameAllSer, va.renameAllDe)?
                bindings.push(b.clone())
                parsed.push((i, f.clone(), fa))
                fieldPats.push(quote { #fid: #b })
            }
            Ok((quote { #enumIdent.#varIdent { #(#fieldPats),* } }, bindings, parsed))
        }
    }
}

func serializeExternalVariant(
    sctx: &SerCtx,
    enumNameLit: &Literal,
    varIdxLit: &Literal,
    varNameLit: &Literal,
    v: &Variant,
    va: &VariantAttrs,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    vi: uint
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    match &v.fields {
        Fields.Unit => Ok(quote {
            #cratePath.Serializer.serializeUnitVariant(__vsc_serializer, #enumNameLit, #varIdxLit, #varNameLit)
        })
        Fields.Unnamed(_) => {
            var active: Vec<uint> = Vec.new()
            for (i, _, fa) in parsed.iter() {
                if !fa.skipSerializing { active.push(*i) }
            }
            if active.len() == 1 && parsed.len() == 1 && parsed[0].2.skipSerializingIf.isNone() {
                let b = &bindings[0]
                let f = &parsed[0].1
                let fa = &parsed[0].2
                let serWith = match &va.serializeWith {
                    Some(p) => Some(p.clone())
                    None => fa.serializeWith.clone()
                }
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &serWith, vi * 1000)
                return Ok(quote {
                    #wDef
                    #cratePath.Serializer.serializeNewtypeVariant(__vsc_serializer, #enumNameLit, #varIdxLit, #varNameLit, #wExpr)
                })
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            for idx in active.iter() {
                let b = &bindings[*idx]
                let f = &parsed[*idx].1
                let fa = &parsed[*idx].2
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#b) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        if !#skipFn(#b) {
                            #cratePath.ser.SerializeTupleVariant.serializeField(&mut __vsc_state, #wExpr)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #cratePath.ser.SerializeTupleVariant.serializeField(&mut __vsc_state, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeTupleVariant(__vsc_serializer, #enumNameLit, #varIdxLit, #varNameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeTupleVariant.end(__vsc_state)
            })
        }
        Fields.Named(_) => {
            var hasFlatten = false
            for (_, _, fa) in parsed.iter() {
                if fa.flatten { hasFlatten = true }
            }
            if hasFlatten {
                let inner = serializeFieldsAsMap(sctx, bindings, parsed, None, None, vi)?
                let helper = Ident.new(format("__VscFlatVar_{vi}").asStr(), Span.callSite())
                return serializeVariantViaWrapper(sctx, enumNameLit, varIdxLit, varNameLit, &inner, bindings, parsed, &helper)
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            for (idx, f, fa) in parsed.iter() {
                if fa.skipSerializing { continue }
                let b = &bindings[*idx]
                let keyLit = Literal.string(fa.nameSer.asStr())
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#b) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        if !#skipFn(#b) {
                            #cratePath.ser.SerializeStructVariant.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                        } else {
                            #cratePath.ser.SerializeStructVariant.skipField(&mut __vsc_state, #keyLit)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #cratePath.ser.SerializeStructVariant.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeStructVariant(__vsc_serializer, #enumNameLit, #varIdxLit, #varNameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeStructVariant.end(__vsc_state)
            })
        }
    }
}

func serializeInternalVariant(
    sctx: &SerCtx,
    tag: &string,
    varNameLit: &Literal,
    v: &Variant,
    va: &VariantAttrs,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    vi: uint
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    let tagLit = Literal.string(tag)
    match &v.fields {
        Fields.Unit => Ok(quote {
            var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #varNameLit, 1)?
            #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #varNameLit)?
            #cratePath.ser.SerializeStruct.end(__vsc_state)
        })
        Fields.Unnamed(_) => {
            if parsed.len() != 1 {
                return Err(Error.new(v.ident.span(), "internally tagged enum cannot contain tuple variants"))
            }
            let b = &bindings[0]
            let f = &parsed[0].1
            let fa = &parsed[0].2
            let serWith = match &va.serializeWith {
                Some(p) => Some(p.clone())
                None => fa.serializeWith.clone()
            }
            let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &serWith, vi * 1000)
            Ok(quote {
                #wDef
                var __vsc_state = #cratePath.Serializer.serializeMap(__vsc_serializer, None)?
                #cratePath.ser.SerializeMap.serializeEntry(&mut __vsc_state, #tagLit, #varNameLit)?
                #cratePath.Serialize.serialize(#wExpr, #cratePath.private.FlatMapSerializer { map: &mut __vsc_state })?
                #cratePath.ser.SerializeMap.end(__vsc_state)
            })
        }
        Fields.Named(_) => {
            var hasFlatten = false
            for (_, _, fa) in parsed.iter() {
                if fa.flatten { hasFlatten = true }
            }
            if hasFlatten {
                return serializeFieldsAsMap(sctx, bindings, parsed, Some(&tagLit), Some(varNameLit), vi)
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            lenExprs.push(quote { 1 as uint })
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            stmts.push(quote {
                #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #varNameLit)?
            })
            for (idx, f, fa) in parsed.iter() {
                if fa.skipSerializing { continue }
                let b = &bindings[*idx]
                let keyLit = Literal.string(fa.nameSer.asStr())
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#b) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        if !#skipFn(#b) {
                            #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                        } else {
                            #cratePath.ser.SerializeStruct.skipField(&mut __vsc_state, #keyLit)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #varNameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeStruct.end(__vsc_state)
            })
        }
    }
}

func serializeAdjacentVariant(
    sctx: &SerCtx,
    tag: &string,
    content: &string,
    enumNameLit: &Literal,
    varNameLit: &Literal,
    v: &Variant,
    va: &VariantAttrs,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    vi: uint
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    let wp = &sctx.wrapParams
    let wa = &sctx.wrapArgs
    let ph = &sctx.wrapPhantom
    let wc = &sctx.whereTok
    let tagLit = Literal.string(tag)
    let contentLit = Literal.string(content)
    match &v.fields {
        Fields.Unit => Ok(quote {
            var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #enumNameLit, 1)?
            #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #varNameLit)?
            #cratePath.ser.SerializeStruct.end(__vsc_state)
        })
        Fields.Unnamed(_) if parsed.len() == 1 && !parsed[0].2.skipSerializing => {
            let b = &bindings[0]
            let f = &parsed[0].1
            let fa = &parsed[0].2
            let serWith = match &va.serializeWith {
                Some(p) => Some(p.clone())
                None => fa.serializeWith.clone()
            }
            let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &serWith, vi * 1000)
            Ok(quote {
                #wDef
                var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #enumNameLit, 2)?
                #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #varNameLit)?
                #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #contentLit, #wExpr)?
                #cratePath.ser.SerializeStruct.end(__vsc_state)
            })
        }
        _ => {
            let innerBody = serializeUntaggedVariant(sctx, varNameLit, v, va, bindings, parsed, vi)?
            let helper = Ident.new(format("__VscAdj_{vi}").asStr(), Span.callSite())
            var structFields: Vec<TokenStream> = Vec.new()
            var initFields: Vec<TokenStream> = Vec.new()
            var unpackStmts: Vec<TokenStream> = Vec.new()
            for (idx, f, _) in parsed.iter() {
                let b = &bindings[*idx]
                let fty = &f.ty
                structFields.push(quote { #b: &vscSerA #fty })
                initFields.push(quote { #b: #b })
                unpackStmts.push(quote { let #b = self.#b })
            }
            Ok(quote {
                struct #helper #wp {
                    #(#structFields;)*
                    marker: core.marker.PhantomData<#ph>
                }
                implement #wp #cratePath.Serialize for #helper #wa #wc {
                    func serialize<__VscS2: #cratePath.Serializer>(&self, __vsc_serializer: __VscS2) -> Result<__VscS2.Ok, __VscS2.Error> {
                        #(#unpackStmts;)*
                        #innerBody
                    }
                }
                var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #enumNameLit, 2)?
                #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #tagLit, #varNameLit)?
                #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #contentLit, &#helper { #(#initFields,)* marker: core.marker.PhantomData })?
                #cratePath.ser.SerializeStruct.end(__vsc_state)
            })
        }
    }
}

func serializeUntaggedVariant(
    sctx: &SerCtx,
    varNameLit: &Literal,
    v: &Variant,
    va: &VariantAttrs,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    vi: uint
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    match &v.fields {
        Fields.Unit => Ok(quote {
            #cratePath.Serializer.serializeUnit(__vsc_serializer)
        })
        Fields.Unnamed(_) => {
            var active: Vec<uint> = Vec.new()
            for (i, _, fa) in parsed.iter() {
                if !fa.skipSerializing { active.push(*i) }
            }
            if active.len() == 1 && parsed.len() == 1 && parsed[0].2.skipSerializingIf.isNone() {
                let b = &bindings[0]
                let f = &parsed[0].1
                let fa = &parsed[0].2
                let serWith = match &va.serializeWith {
                    Some(p) => Some(p.clone())
                    None => fa.serializeWith.clone()
                }
                return match &serWith {
                    Some(funcPath) => Ok(quote { #funcPath(#b, __vsc_serializer) })
                    None => Ok(quote { #cratePath.Serialize.serialize(#b, __vsc_serializer) })
                }
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            for idx in active.iter() {
                let b = &bindings[*idx]
                let f = &parsed[*idx].1
                let fa = &parsed[*idx].2
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#b) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        if !#skipFn(#b) {
                            #cratePath.ser.SerializeTuple.serializeElement(&mut __vsc_state, #wExpr)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #cratePath.ser.SerializeTuple.serializeElement(&mut __vsc_state, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeTuple(__vsc_serializer, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeTuple.end(__vsc_state)
            })
        }
        Fields.Named(_) => {
            var hasFlatten = false
            for (_, _, fa) in parsed.iter() {
                if fa.flatten { hasFlatten = true }
            }
            if hasFlatten {
                return serializeFieldsAsMap(sctx, bindings, parsed, None, None, vi)
            }
            var lenExprs: Vec<TokenStream> = Vec.new()
            var defs: Vec<TokenStream> = Vec.new()
            var stmts: Vec<TokenStream> = Vec.new()
            for (idx, f, fa) in parsed.iter() {
                if fa.skipSerializing { continue }
                let b = &bindings[*idx]
                let keyLit = Literal.string(fa.nameSer.asStr())
                let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
                defs.push(wDef)
                if let Some(skipFn) = &fa.skipSerializingIf {
                    lenExprs.push(quote { if #skipFn(#b) { 0 as uint } else { 1 as uint } })
                    stmts.push(quote {
                        if !#skipFn(#b) {
                            #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                        } else {
                            #cratePath.ser.SerializeStruct.skipField(&mut __vsc_state, #keyLit)?
                        }
                    })
                } else {
                    lenExprs.push(quote { 1 as uint })
                    stmts.push(quote {
                        #cratePath.ser.SerializeStruct.serializeField(&mut __vsc_state, #keyLit, #wExpr)?
                    })
                }
            }
            let lenTok = sumUint(&lenExprs)
            Ok(quote {
                #(#defs;)*
                var __vsc_state = #cratePath.Serializer.serializeStruct(__vsc_serializer, #varNameLit, #lenTok)?
                #(#stmts;)*
                #cratePath.ser.SerializeStruct.end(__vsc_state)
            })
        }
    }
}

func serializeFieldsAsMap(
    sctx: &SerCtx,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    tagKey: Option<&Literal>,
    tagVal: Option<&Literal>,
    vi: uint
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    var defs: Vec<TokenStream> = Vec.new()
    var stmts: Vec<TokenStream> = Vec.new()
    if let (Some(tk), Some(tv)) = (tagKey, tagVal) {
        stmts.push(quote {
            #cratePath.ser.SerializeMap.serializeEntry(&mut __vsc_state, #tk, #tv)?
        })
    }
    for (idx, f, fa) in parsed.iter() {
        if fa.skipSerializing { continue }
        let b = &bindings[*idx]
        let (wDef, wExpr) = wrapSerializeWith(sctx, quote { #b }, &f.ty, &fa.serializeWith, vi * 1000 + *idx)
        defs.push(wDef)
        if fa.flatten {
            let call = quote {
                #cratePath.Serialize.serialize(#wExpr, #cratePath.private.FlatMapSerializer { map: &mut __vsc_state })?
            }
            if let Some(skipFn) = &fa.skipSerializingIf {
                stmts.push(quote { if !#skipFn(#b) { #call } })
            } else {
                stmts.push(call)
            }
        } else {
            let keyLit = Literal.string(fa.nameSer.asStr())
            let call = quote {
                #cratePath.ser.SerializeMap.serializeEntry(&mut __vsc_state, #keyLit, #wExpr)?
            }
            if let Some(skipFn) = &fa.skipSerializingIf {
                stmts.push(quote { if !#skipFn(#b) { #call } })
            } else {
                stmts.push(call)
            }
        }
    }
    Ok(quote {
        #(#defs;)*
        var __vsc_state = #cratePath.Serializer.serializeMap(__vsc_serializer, None)?
        #(#stmts;)*
        #cratePath.ser.SerializeMap.end(__vsc_state)
    })
}

func serializeVariantViaWrapper(
    sctx: &SerCtx,
    enumNameLit: &Literal,
    varIdxLit: &Literal,
    varNameLit: &Literal,
    innerBody: &TokenStream,
    bindings: &[Ident],
    parsed: &[(uint, Field, FieldAttrs)],
    helper: &Ident
) -> Result<TokenStream> {
    let cratePath = &sctx.cratePath
    let wp = &sctx.wrapParams
    let wa = &sctx.wrapArgs
    let ph = &sctx.wrapPhantom
    let wc = &sctx.whereTok
    var structFields: Vec<TokenStream> = Vec.new()
    var initFields: Vec<TokenStream> = Vec.new()
    var unpackStmts: Vec<TokenStream> = Vec.new()
    for (idx, f, _) in parsed.iter() {
        let b = &bindings[*idx]
        let fty = &f.ty
        structFields.push(quote { #b: &vscSerA #fty })
        initFields.push(quote { #b: #b })
        unpackStmts.push(quote { let #b = self.#b })
    }
    Ok(quote {
        struct #helper #wp {
            #(#structFields;)*
            marker: core.marker.PhantomData<#ph>
        }
        implement #wp #cratePath.Serialize for #helper #wa #wc {
            func serialize<__VscS2: #cratePath.Serializer>(&self, __vsc_serializer: __VscS2) -> Result<__VscS2.Ok, __VscS2.Error> {
                #(#unpackStmts;)*
                #innerBody
            }
        }
        #cratePath.Serializer.serializeNewtypeVariant(__vsc_serializer, #enumNameLit, #varIdxLit, #varNameLit, &#helper { #(#initFields,)* marker: core.marker.PhantomData })
    })
}

func sumUint(parts: &[TokenStream]) -> TokenStream {
    if parts.isEmpty() {
        return quote { 0 as uint }
    }
    var acc = parts[0].clone()
    var i: uint = 1
    while i < parts.len() {
        let next = &parts[i]
        acc = quote { (#acc) + (#next) }
        i += 1
    }
    acc
}
