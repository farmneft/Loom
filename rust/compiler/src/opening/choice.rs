//! Which page a screen with a folder of changes opens, decided before anything in a change is used.

use crate::changes::{record::Versioning, signing::Signer, storage::Folder};
use loom_wire_bytes::decode_base64;
use std::{path::PathBuf, rc::Rc};

/// What the running build says about the screen; a change made for something else is not shown.
pub struct Base<'a> {
    pub flavour: &'a str,
    pub build: &'a str,
    pub abi: &'a str,
    pub revision: i64,
    pub screen: &'a str,
}

/// The screen that opens and its folder of changes.
pub struct Screen<'a> {
    pub id: &'a str,
    pub folder: &'a str,
    /// The signing key in base64.
    pub key: Option<&'a str>,
    pub signed: bool,
    pub base: Option<Base<'a>>,
    pub locked: bool,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Choice {
    /// The page the caller brought, with the reason when a change is there and is not used.
    Ordinary(Option<String>),
    /// The changed text, for the isolated compiler.
    Compile(Vec<u8>),
}

pub fn choose(screen: &Screen<'_>) -> Choice {
    let folder = folder(screen);
    let Some(path) = folder.override_path(screen.id) else { return Choice::Ordinary(None) };
    if path.extension().is_none_or(|extension| extension != "loom") {
        return Choice::Ordinary(Some("only .loom source files are accepted".into()));
    }
    let data = match folder.read_source(&path) {
        Ok(data) => data,
        Err(error) => return Choice::Ordinary(Some(error.to_string())),
    };
    match folder.rejection(&path, &data).or_else(|| folder.version_problem(screen.id, &data)) {
        Some(problem) => Choice::Ordinary(Some(problem)),
        None => Choice::Compile(data),
    }
}

fn folder(screen: &Screen<'_>) -> Folder {
    let key = screen.key.and_then(|key| decode_base64(key.as_bytes()));
    let versioning = screen.base.as_ref().map(|base| {
        let mut versioning = Versioning::new(base.flavour, base.build, base.abi);
        let (revision, name) = (base.revision, base.screen.to_owned());
        versioning.revision = Rc::new(move || revision);
        versioning.screen = Rc::new(move |_| name.clone());
        versioning
    });
    let locked = screen.locked;
    Folder {
        directory: Some(PathBuf::from(screen.folder)),
        signer: Some(Rc::new(Signer::new(move || key.clone()))),
        require_signatures: screen.signed,
        versioning,
        locked: Some(Rc::new(move |_| locked)),
        now: None,
    }
}

#[cfg(test)]
mod tests;
