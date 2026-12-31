#![forbid(unsafe_code)]
use loom_tools::{
    Value,
    budget::{Budget, evaluate},
    json,
    protocol::Fields,
    runner::{Fonts, budget::command},
};
use std::fs;

const NAMES: [&str; 6] = [
    "cpuMs",
    "firstFrameMs",
    "frameMs",
    "hitches",
    "memoryMB",
    "prepareMs",
];

#[test]
fn budget_compares_a_page_with_its_limits() {
    let root = std::env::temp_dir().join(format!("loom-budget-{}", std::process::id()));
    fs::create_dir_all(&root).unwrap();
    let page = root.join("page.loom");
    let limits = page.with_extension("budget.json");
    fs::write(
        &page,
        r#"
meta presentation = "sheet"
state title = "Rows"
Scroll {
    VStack {
        Text(title)
        for row in range(6) key row { Text(str(row)).frame(height: 300) }
    }
}
"#,
    )
    .unwrap();
    fs::write(
        page.with_extension("mock.json"),
        r#"{"scenarios":{"update":{"update":{"title":"More"}}}}"#,
    )
    .unwrap();
    let words = |more: &[&str]| {
        let mut words = vec![page.to_str().unwrap().to_owned()];
        words.extend(more.iter().map(|word| word.to_string()));
        words
    };
    let kept = NAMES
        .map(|name| format!(r#""{name}":1000000000"#))
        .join(",");
    fs::write(&limits, format!("{{{kept}}}")).unwrap();
    let (text, passed) = command(&words(&["--json"]), Fonts::Fixed).unwrap();
    let report = json::parse(&text).unwrap();
    assert!(passed, "{text}");
    assert_eq!(report.field("ok"), &Value::Bool(true));
    assert_eq!(report.field("passed"), &Value::Bool(true));
    assert_eq!(report.string("kind"), Some("sheet"));
    assert_eq!(report.integer("samples"), Some(3));
    assert_eq!(report.field("scroll"), &Value::Bool(true));
    assert_eq!(report.string("switch"), Some("reopen"));
    assert_eq!(report.field("regressions"), &Value::list(vec![]));
    for name in NAMES {
        assert!(report.field("measured").field(name).as_double().is_some());
    }
    fs::write(
        &limits,
        r#"{"cpuMs":0,"prepareMs":0,"frameMs":1e9,"hitches":1e9}"#,
    )
    .unwrap();
    let (text, passed) = command(&words(&["--scenario", "update"]), Fonts::Fixed).unwrap();
    let report = json::parse(&text).unwrap();
    assert!(!passed);
    assert_eq!(report.field("ok"), &Value::Null);
    assert_eq!(report.string("switch"), Some("mock update"));
    let regressions = report.field("regressions").as_list().unwrap();
    let over = |name| {
        regressions.iter().filter_map(Value::as_str).any(|line| {
            line.strip_prefix(name)
                .is_some_and(|rest| rest.starts_with(' ') && rest.ends_with(" > 0.000"))
        })
    };
    let cpu = report.field("measured").field("cpuMs").as_double().unwrap();
    assert_eq!(over("cpuMs"), cpu > 0.);
    assert!(over("prepareMs"));
    let wide = report.field("limits");
    assert_eq!(wide.integer("firstFrameMs"), Some(50));
    fs::write(&limits, r#"{"seconds":1}"#).unwrap();
    assert_eq!(
        command(&words(&[]), Fonts::Fixed).unwrap_err(),
        "Unknown or invalid screen budget: seconds"
    );
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn a_limits_file_names_each_limit_once() {
    let root = std::env::temp_dir().join(format!("loom-budget-file-{}", std::process::id()));
    fs::create_dir_all(&root).unwrap();
    let file = root.join("page.budget.json");
    let many = (0..512)
        .map(|index| format!(r#""{index}":1"#))
        .collect::<Vec<_>>()
        .join(",");
    for text in [
        r#"{"cpuMs":1,"cpuMs":2}"#.to_owned(),
        r#"{"cost":{"views":1,"views":1}}"#.to_owned(),
        format!("{{{many}}}"),
    ] {
        fs::write(&file, text).unwrap();
        let error = Budget::load(&file, "screen").err();
        assert_eq!(
            error.as_deref(),
            Some("Expected a numeric budget object in page.budget.json")
        );
    }
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn budget_reads_the_library_beside_the_screen() {
    let root = std::env::temp_dir().join(format!("loom-budget-sidecar-{}", std::process::id()));
    fs::create_dir_all(&root).unwrap();
    let page = root.join("sidecar.loom");
    let libraries = page.with_extension("libraries.json");
    let mock = page.with_extension("mock.json");
    let limits = page.with_extension("budget.json");
    let manifest = r#"{"name":"shop","summary":"Test shop library","functions":[{"name":"shop.price","parameters":["item"],"optional":0,"kind":"pure","access":"app","summary":"Returns formatted price"}]}"#;
    fs::write(
        &page,
        "import shop\nVStack { Text(shop.price(1)).id(\"price\") }\n",
    )
    .unwrap();
    fs::write(&libraries, manifest).unwrap();
    fs::write(&mock, r#"{"libraries":{"shop.price":"42 USD"}}"#).unwrap();
    let kept = NAMES
        .map(|name| format!(r#""{name}":1000000000"#))
        .join(",");
    fs::write(&limits, format!("{{{kept}}}")).unwrap();

    let without = vec![page.to_str().unwrap().to_owned(), "--json".to_owned()];
    let (implicit, passed) = command(&without, Fonts::Fixed).unwrap();
    assert!(passed, "{implicit}");
    assert_eq!(json::parse(&implicit).unwrap().field("passed"), &Value::Bool(true));

    let with = vec![
        page.to_str().unwrap().to_owned(),
        "--library".to_owned(),
        libraries.to_str().unwrap().to_owned(),
        "--json".to_owned(),
    ];
    let (text, passed) = command(&with, Fonts::Fixed).unwrap();
    let report = json::parse(&text).unwrap();
    assert!(passed, "{text}");
    assert_eq!(report.field("ok"), &Value::Bool(true));
    assert_eq!(report.field("passed"), &Value::Bool(true));
    assert_eq!(report.field("regressions"), &Value::list(vec![]));
    for name in NAMES {
        assert!(report.field("measured").field(name).as_double().is_some());
    }
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn a_page_has_the_limits_of_its_presentation_and_its_file_replaces_the_named_ones() {
    let limits = |presentation: &str, text: Option<&str>| {
        Budget::parse(presentation, "page.budget.json", text.map(str::as_bytes))
            .unwrap()
            .limits
            .into_iter()
            .collect::<Vec<_>>()
    };
    let expected = |values: [f64; 6]| {
        NAMES
            .iter()
            .zip(values)
            .map(|(&name, value)| (name.to_owned(), value))
            .collect::<Vec<_>>()
    };
    let screen = expected([200., 100., 33.34, 1., 32., 50.]);
    let compact = expected([80., 50., 33.34, 1., 12., 25.]);
    assert_eq!(limits("screen", None), screen);
    assert_eq!(limits("custom", None), screen);
    for presentation in ["modal", "popover", "sheet"] {
        assert_eq!(limits(presentation, None), compact);
    }
    assert_eq!(
        limits("sheet", Some(r#"{"cpuMs":40.5,"hitches":2,"memoryMB":0}"#)),
        expected([40.5, 50., 33.34, 2., 0., 25.])
    );
}

#[test]
fn a_limits_file_that_is_not_numbers_is_refused() {
    let costs = Budget::parse(
        "screen",
        "page.budget.json",
        Some(br#"{"cpuMs":40.5,"cost":{"views":10,"layers":4.5,"workPerFrame":8}}"#),
    )
    .unwrap();
    assert_eq!(costs.costs.len(), 3);
    assert_eq!(costs.source.as_deref(), Some("page.budget.json"));
    let plain = Budget::parse("screen", "page.budget.json", Some(br#"{"cpuMs":10}"#)).unwrap();
    assert_eq!(plain.source, None);
    let long = format!("{}{{}}", " ".repeat(4096));
    for text in [
        "",
        r#"{"unknown":1}"#,
        r#"{"memoryMB":-1}"#,
        r#"{"hitches":0.5}"#,
        r#"{"frameMs":1e309}"#,
        r#"{"cpuMs":"12"}"#,
        r#"{"cpuMs":true}"#,
        r#"{"cost":{"blurs":false}}"#,
        r#"{"cost":{"unknown":1}}"#,
        r#"{"cost":true}"#,
        "[]",
        "{",
        &long,
    ] {
        let root = std::env::temp_dir().join(format!("loom-budget-bad-{}", std::process::id()));
        fs::create_dir_all(&root).unwrap();
        let file = root.join("page.budget.json");
        fs::write(&file, text).unwrap();
        assert!(Budget::load(&file, "screen").is_err(), "{text}");
        fs::remove_file(&file).unwrap();
        fs::create_dir(&file).unwrap();
        assert!(Budget::load(&file, "screen").is_err());
        fs::remove_dir_all(root).unwrap();
    }
}

#[test]
fn a_metric_is_the_upper_median_of_its_samples() {
    let limits = [("cpuMs", 10.), ("frameMs", 5.), ("hitches", 1.), ("memoryMB", 32.)]
        .map(|(name, limit)| (name.to_owned(), limit))
        .into_iter()
        .collect();
    let samples = [
        vec![("cpuMs", 1.), ("frameMs", 1.), ("hitches", 0.)],
        vec![("cpuMs", 9.), ("frameMs", 2.), ("hitches", 1.)],
        vec![("cpuMs", 10.), ("frameMs", 7.), ("hitches", 2.)],
        vec![("cpuMs", 30.), ("frameMs", 9.)],
    ];
    let (measured, over) = evaluate(&limits, &samples);
    assert_eq!(
        measured.into_iter().collect::<Vec<_>>(),
        [("cpuMs".to_owned(), 10.), ("frameMs".to_owned(), 7.), ("hitches".to_owned(), 1.)]
    );
    assert_eq!(over, ["frameMs 7.000 > 5.000", "memoryMB unavailable"]);
}
