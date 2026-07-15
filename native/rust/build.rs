use std::env;
use std::path::PathBuf;
use std::process::Command;

fn main() {
    println!("cargo:rerun-if-changed=../box3d_adapter.c");
    println!("cargo:rerun-if-changed=../box3d_adapter.h");

    let out_dir = PathBuf::from(env::var("OUT_DIR").expect("OUT_DIR"));
    let object = out_dir.join("box3d_adapter.o");
    let archive = out_dir.join("liblag_box3d_adapter.a");
    let cc = env::var("CC").unwrap_or_else(|_| "cc".to_string());
    let ar = env::var("AR").unwrap_or_else(|_| "ar".to_string());

    let status = Command::new(&cc)
        .args([
            "-std=c11",
            "-Wall",
            "-Wextra",
            "-Werror",
            "-I..",
            "-c",
            "../box3d_adapter.c",
            "-o",
        ])
        .arg(&object)
        .status()
        .expect("failed to run C compiler");
    assert!(status.success(), "C compiler failed");

    let status = Command::new(&ar)
        .arg("crus")
        .arg(&archive)
        .arg(&object)
        .status()
        .expect("failed to run ar");
    assert!(status.success(), "archiver failed");

    println!("cargo:rustc-link-search=native={}", out_dir.display());
    println!("cargo:rustc-link-lib=static=lag_box3d_adapter");
}
