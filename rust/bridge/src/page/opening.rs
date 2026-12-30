//! The fields of an opening that name a screen and its folder of changes. They end the config:
//! `"screen", {id, folder, key, signed, locked, app, base: {flavour, build, abi, revision, screen}}`.

use super::input::{integer, list, packet, text};
use loom_compiler::opening::choice::{Base, Choice, Screen, choose};
use loom_runtime::{document::decode_with_trust, model::Trust, session::Input};

fn field<'a>(fields: &[(&str, Input<'a>)], name: &str) -> Option<Input<'a>> {
    fields
        .iter()
        .find(|(key, _)| *key == name)
        .map(|&(_, value)| value)
}

pub(super) fn without_screen<'a, 'b>(mode: &'a [Input<'b>]) -> &'a [Input<'b>] {
    match mode {
        [mode @ .., Input::Text("screen"), Input::Record(_)] => mode,
        _ => mode,
    }
}

/// The text to compile when the screen has a change that may be shown. In every other case the document
/// that came with the call is the page.
pub(super) fn changed_text(document: &[u8], access: Trust, config: &[u8]) -> Option<Vec<u8>> {
    let (changed, app) = packet(config, |root| {
        let [.., Input::Text("screen"), Input::Record(fields)] = list(root)? else {
            return None;
        };
        let flag = |name: &str| matches!(field(fields, name), Some(Input::Bool(true)));
        let base = match field(fields, "base") {
            Some(Input::Record(base)) => Some(Base {
                flavour: field(base, "flavour").and_then(text)?,
                build: field(base, "build").and_then(text)?,
                abi: field(base, "abi").and_then(text)?,
                revision: field(base, "revision").and_then(integer)?,
                screen: field(base, "screen").and_then(text)?,
            }),
            _ => None,
        };
        let screen = Screen {
            id: field(fields, "id").and_then(text)?,
            folder: field(fields, "folder").and_then(text)?,
            key: field(fields, "key").and_then(text),
            signed: flag("signed"),
            base,
            locked: flag("locked"),
        };
        Some((choose(&screen), flag("app")))
    })?;
    let Choice::Compile(text) = changed else {
        return None;
    };
    // A sensitive screen takes no change, unless the folder is the app's own.
    let sensitive =
        !app && decode_with_trust(document, access).is_ok_and(|page| page.meta_flag("sensitive"));
    (!sensitive).then_some(text)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::page::{
        Reason,
        app_tests::{measure, sent},
        host,
        motion_tests::test_document,
        open_hosted,
    };
    use loom_runtime::session::Input::{Bool, Int, List, Null, Record, Text};

    fn open(document: &[u8], folder: &str, app: bool) -> crate::LoomBridgeAnswer {
        let surface = [Int(0), Int(0), Int(0), Int(1), Int(1), Int(0), Null, Int(0)];
        let fields = [
            ("id", Text("demo")),
            ("folder", Text(folder)),
            ("app", Bool(app)),
        ];
        let config = [
            List(&surface),
            List(&[]),
            List(&[]),
            Record(&[]),
            Null,
            Bool(true),
            Text("drawsPins"),
            Text("screen"),
            Record(&fields),
        ];
        open_hosted(
            Some(document),
            2,
            Some(&sent("LPI1", &config)),
            host::Asker::new(1, measure),
        )
    }

    #[test]
    fn an_opening_by_name_answers_with_the_page_or_with_the_text_to_compile() {
        let root = std::env::temp_dir().join(format!("loom-opening-{}", std::process::id()));
        std::fs::create_dir_all(&root).unwrap();
        let folder = root.to_str().unwrap();
        let page = test_document(r#"Text("ordinary")"#);
        assert_eq!(open(&page, folder, false).reason, 0);
        std::fs::write(root.join("demo.loom"), "changed").unwrap();
        let answer = open(&page, folder, false);
        assert_eq!(answer.reason, Reason::CompileText as u32);
        // The text handed over is the text that was checked: the file is not read again.
        std::fs::write(root.join("demo.loom"), "swapped").unwrap();
        assert_eq!(&*crate::find::<Vec<u8>>(answer.id).unwrap(), b"changed");
        let source = "meta sensitive = true\nText(\"card\")";
        let sensitive = test_document(source);
        assert_eq!(open(&sensitive, folder, false).reason, 0);
        assert_eq!(
            open(&sensitive, folder, true).reason,
            Reason::CompileText as u32
        );
        std::fs::remove_dir_all(&root).unwrap();
    }
}
