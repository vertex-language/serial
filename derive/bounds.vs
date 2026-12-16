package serial_derive

import { Ident, Span, ToTokens, TokenStream } from "macros"
import { quote } from "quote"
import {
    DeriveInput, GenericArgument, GenericParam, Generics, Lifetime,
    LifetimeParam, Path, PathArguments, PredicateLifetime, PredicateType,
    TraitBound, Type, TypeParam, TypeParamBound, WhereClause, WherePredicate,
    parseStr
} from "syntax"

/// Collects all lifetime names referenced inside `ty`.
public func collectTypeLifetimes(ty: &Type, out: &mut Vec<String>) {
    match ty {
        Type.Reference(r) => {
            if let Some(lt) = &r.lifetime {
                pushUnique(out, lt.ident.toString())
            }
            collectTypeLifetimes(&*r.elem, out)
        }
        Type.Ptr(p) => collectTypeLifetimes(&*p.elem, out)
        Type.Slice(s) => collectTypeLifetimes(&*s.elem, out)
        Type.Array(a) => collectTypeLifetimes(&*a.elem, out)
        Type.Paren(p) => collectTypeLifetimes(&*p.elem, out)
        Type.Tuple(t) => {
            for e in t.elems.iter() {
                collectTypeLifetimes(e, out)
            }
        }
        Type.Path(tp) => {
            for seg in tp.path.segments.iter() {
                if let PathArguments.AngleBracketed(ab) = &seg.arguments {
                    for arg in ab.args.iter() {
                        match arg {
                            GenericArgument.Lifetime(lt) => pushUnique(out, lt.ident.toString())
                            GenericArgument.Type(t) => collectTypeLifetimes(t, out)
                            GenericArgument.AssocType(a) => collectTypeLifetimes(&a.ty, out)
                            _ => {}
                        }
                    }
                }
            }
        }
        _ => {}
    }
}

/// Checks if a type is a borrowed reference like `&a string` or `&a [uint8]`,
/// which serde automatically borrows (`de: a`) when deserializing.
public func autoBorrowedLifetimes(ty: &Type, out: &mut Vec<String>) {
    if let Type.Reference(r) = ty {
        if let Some(lt) = &r.lifetime {
            let isStr = match &*r.elem {
                Type.Path(tp) => tp.path.isIdent("string") || tp.path.isIdent("Str")
                Type.Slice(s) => match &*s.elem {
                    Type.Path(tp) => tp.path.isIdent("uint8")
                    _ => false
                }
                _ => false
            }
            if isStr {
                pushUnique(out, lt.ident.toString())
            }
        }
    }
}

func pushUnique(out: &mut Vec<String>, item: String) {
    if item == "static" || item == "_" {
        return
    }
    if !out.iter().any(func(x) { *x == item }) {
        out.push(item)
    }
}

/// Builds the `Generics` for `implement<...> Serialize for ...`.
public func buildSerGenerics(
    orig: &Generics,
    container: &ContainerAttrs,
    extraBounds: &[WherePredicate]
) -> Generics {
    var g = orig.clone()
    let cratePath = &container.cratePath
    let hasExplicitContainerBound = container.serBound.isSome()
    var wc = g.makeWhereClause()

    if let Some(preds) = &container.serBound {
        for p in preds.iter() {
            wc.predicates.push(p.clone())
        }
    } else if !hasExplicitContainerBound {
        for p in orig.params.iter() {
            if let GenericParam.Type(tp) = p {
                let id = &tp.ident
                let pred: WherePredicate = parseStr(format("{id}: {}.Serialize", cratePath.toText()).asStr()).unwrap()
                wc.predicates.push(pred)
            }
        }
    }
    for p in extraBounds.iter() {
        wc.predicates.push(p.clone())
    }
    // Strip defaults from type/const params in impl headers.
    for p in g.params.iterMut() {
        match p {
            GenericParam.Type(tp) => { tp.default = None }
            GenericParam.Const(cp) => { cp.default = None }
            _ => {}
        }
    }
    g
}

/// Chooses the deserialization lifetime name (`de`, or `de0` if `de` is already used).
public func deLifetimeName(orig: &Generics) -> String {
    var used: Vec<String> = Vec.new()
    for lt in orig.lifetimes().iter() {
        used.push(lt.lifetime.ident.toString())
    }
    if !used.iter().any(func(x) { x.asStr() == "de" }) {
        return "de".toString()
    }
    var n: uint = 0
    loop {
        let cand = format("de{n}")
        if !used.iter().any(func(x) { *x == cand }) {
            return cand
        }
        n += 1
    }
}

/// Builds the `Generics` for `implement<de, ...> Deserialize<de> for ...`.
public func buildDeGenerics(
    orig: &Generics,
    container: &ContainerAttrs,
    deLt: &Ident,
    borrowedLifetimes: &[String],
    extraBounds: &[WherePredicate]
) -> Generics {
    var g = orig.clone()
    let cratePath = &container.cratePath

    // Prepend `de` lifetime (with `: a + b` for borrowed lifetimes).
    var deBounds: Vec<Lifetime> = Vec.new()
    for lt in borrowedLifetimes.iter() {
        deBounds.push(Lifetime.new(lt.asStr(), Span.callSite()))
    }
    let deParam = GenericParam.Lifetime(LifetimeParam {
        attrs: Vec.new(),
        lifetime: Lifetime { ident: deLt.clone() },
        bounds: deBounds
    })
    var newParams: Vec<GenericParam> = Vec.new()
    newParams.push(deParam)
    for p in g.params.intoIter() {
        match p {
            GenericParam.Type(var tp) => {
                tp.default = None
                newParams.push(GenericParam.Type(tp))
            }
            GenericParam.Const(var cp) => {
                cp.default = None
                newParams.push(GenericParam.Const(cp))
            }
            other => newParams.push(other)
        }
    }
    g.params = newParams

    var wc = g.makeWhereClause()
    if let Some(preds) = &container.deBound {
        for p in preds.iter() {
            wc.predicates.push(p.clone())
        }
    } else {
        for p in orig.params.iter() {
            if let GenericParam.Type(tp) = p {
                let id = &tp.ident
                let pred: WherePredicate = parseStr(format("{id}: {}.Deserialize<{deLt}>", cratePath.toText()).asStr()).unwrap()
                wc.predicates.push(pred)
            }
        }
    }
    for p in extraBounds.iter() {
        wc.predicates.push(p.clone())
    }
    g
}

/// Returns `(visitorParams, visitorTyArgs, phantomTy)` for an inner `Visitor` struct
/// that carries the outer type's generic parameters plus `de`.
public func visitorGenerics(orig: &Generics, deLt: &Ident) -> (TokenStream, TokenStream, TokenStream) {
    var params: Vec<TokenStream> = Vec.new()
    var args: Vec<TokenStream> = Vec.new()
    var phantomElems: Vec<TokenStream> = Vec.new()

    params.push(quote { #deLt })
    args.push(quote { #deLt })
    phantomElems.push(quote { &#deLt () })

    for p in orig.params.iter() {
        match p {
            GenericParam.Lifetime(lp) => {
                let lt = &lp.lifetime
                params.push(quote { #lt })
                args.push(quote { #lt })
                phantomElems.push(quote { &#lt () })
            }
            GenericParam.Type(tp) => {
                let id = &tp.ident
                params.push(quote { #id })
                args.push(quote { #id })
                phantomElems.push(quote { #id })
            }
            GenericParam.Const(cp) => {
                let id = &cp.ident
                let ty = &cp.ty
                params.push(quote { const #id: #ty })
                args.push(quote { #id })
            }
        }
    }

    let pTokens = quote { <#(#params),*> }
    let aTokens = quote { <#(#args),*> }
    let phTokens = quote { (#(#phantomElems,)*) }
    (pTokens, aTokens, phTokens)
}

/// Builds the impl-parameter list (without bounds) and argument list for helper
/// structs that capture the container's lifetimes/types/consts (for `Serialize` helpers).
public func helperGenerics(orig: &Generics) -> (TokenStream, TokenStream, bool) {
    if orig.params.isEmpty() {
        return (TokenStream.new(), TokenStream.new(), false)
    }
    var params: Vec<TokenStream> = Vec.new()
    var args: Vec<TokenStream> = Vec.new()
    for p in orig.params.iter() {
        match p {
            GenericParam.Lifetime(lp) => {
                let lt = &lp.lifetime
                params.push(quote { #lt })
                args.push(quote { #lt })
            }
            GenericParam.Type(tp) => {
                let id = &tp.ident
                params.push(quote { #id })
                args.push(quote { #id })
            }
            GenericParam.Const(cp) => {
                let id = &cp.ident
                let ty = &cp.ty
                params.push(quote { const #id: #ty })
                args.push(quote { #id })
            }
        }
    }
    (quote { <#(#params),*> }, quote { <#(#args),*> }, true)
}

/// Formats `where ...` clause tokens (empty if no predicates).
public func whereTokens(wc: &Option<WhereClause>) -> TokenStream {
    match wc {
        Some(w) if !w.predicates.isEmpty() => w.toTokenStream()
        _ => TokenStream.new()
    }
}
