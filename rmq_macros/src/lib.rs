use proc_macro2::TokenStream;
use quote::quote;
use syn::{DeriveInput, parse_quote, parse2};

#[proc_macro_derive(RMQDeserializer)]
pub fn rmq_deserializer_derive(
    input: proc_macro::TokenStream
) -> proc_macro::TokenStream {
    impl_derializer_derive(input.into())
        .unwrap_or_else(syn::Error::into_compile_error)
        .into()
}

fn impl_derializer_derive(input: TokenStream) -> syn::Result<TokenStream> {
    let ast: DeriveInput = parse2(input)?;
    let name = &ast.ident;
    let mut generics = ast.generics;

    generics
        .make_where_clause()
        .predicates
        .push(parse_quote!(Self: ::serde::de::DeserializeOwned + ::serde::Serialize));

    let (impl_generics, ty_generics, where_clause) = generics.split_for_impl();

    Ok(quote! {
        impl #impl_generics RMQDeserializer for #name #ty_generics #where_clause {}
    })
}
