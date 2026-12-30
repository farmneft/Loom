use super::*;
use crate::changes::record::State;
use std::{fs, path::Path};

const KEY: &str = "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=";
const OTHER_KEY: &str = "Hx4dHBsaGRgXFhUUExIREA8ODQwLCgkIBwYFBAMCAQA=";
const TEXT: &str = "screen \"Changed\" { Text(\"changed\") }";

fn base() -> Base<'static> {
    Base { flavour: "telegram", build: "1", abi: "1", revision: 1, screen: "abc" }
}

fn screen(folder: &Path) -> Screen<'_> {
    Screen {
        id: "demo",
        folder: folder.to_str().unwrap(),
        key: Some(KEY),
        signed: true,
        base: Some(base()),
        locked: false,
    }
}

/// A folder with one signed change and its record.
fn changed(name: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("loom-choice-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let directory = root.join("changes");
    fs::create_dir_all(&directory).unwrap();
    super::folder(&screen(&directory)).write_override("demo", TEXT, "", None, State::Current).unwrap();
    directory
}

fn refused(choice: Choice) -> String {
    match choice {
        Choice::Ordinary(Some(reason)) => reason,
        other => panic!("{other:?}"),
    }
}

#[test]
fn a_signed_change_with_its_record_is_compiled() {
    let directory = changed("good");
    assert_eq!(choose(&screen(&directory)), Choice::Compile(TEXT.as_bytes().to_vec()));
}

#[test]
fn a_changed_byte_keeps_the_ordinary_page() {
    let directory = changed("byte");
    fs::write(directory.join("demo.loom"), TEXT.replace("changed", "chanGed")).unwrap();
    assert_eq!(refused(choose(&screen(&directory))), "signature does not match");
}

#[test]
fn a_wrong_key_keeps_the_ordinary_page() {
    let directory = changed("key");
    let other = Screen { key: Some(OTHER_KEY), ..screen(&directory) };
    assert_eq!(refused(choose(&other)), "signature does not match");
    let none = Screen { key: None, ..screen(&directory) };
    assert_eq!(refused(choose(&none)), "no signing key");
}

#[test]
fn a_missing_record_keeps_the_ordinary_page() {
    let directory = changed("record");
    let folder = super::folder(&screen(&directory));
    fs::remove_file(folder.record_path("demo")).unwrap();
    assert!(refused(choose(&screen(&directory))).ends_with("has no version record, so its base is unknown"));
}

#[cfg(unix)]
#[test]
fn a_link_that_leads_out_of_the_folder_is_not_read() {
    let directory = changed("link");
    let outside = directory.parent().unwrap().join("outside.loom");
    fs::rename(directory.join("demo.loom"), &outside).unwrap();
    std::os::unix::fs::symlink(&outside, directory.join("demo.loom")).unwrap();
    assert_eq!(refused(choose(&screen(&directory))), "expected a regular Loom source file of at most 1 MiB");
}

#[test]
fn rules_apply_in_the_order_of_the_resolver() {
    let directory = changed("order");
    let locked = Screen { locked: true, ..screen(&directory) };
    assert_eq!(choose(&locked), Choice::Ordinary(None));
    let other = Screen { id: "other", ..screen(&directory) };
    assert_eq!(choose(&other), Choice::Ordinary(None));
    let moved = Screen { base: Some(Base { screen: "def", ..base() }), ..screen(&directory) };
    assert!(refused(choose(&moved)).starts_with("outdated: the change was made for "));
    fs::write(directory.join("demo.loom"), "x").unwrap();
    assert_eq!(refused(choose(&moved)), "signature does not match");
    fs::remove_file(directory.join("demo.loom")).unwrap();
    fs::write(directory.join("demo.loomb"), "x").unwrap();
    assert_eq!(refused(choose(&screen(&directory))), "only .loom source files are accepted");
}
