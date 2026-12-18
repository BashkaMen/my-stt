use std::ffi::{CStr, CString, c_char};
use std::{fs, ptr, slice};

use tinyasr::{DEFAULT_BEAM, Files, Models, Transcription};

pub struct SttEngine(Models);

#[unsafe(no_mangle)]
pub unsafe extern "C" fn init_engine(asr_path: *const c_char, vad_path: *const c_char, threads: u32, error: *mut *mut c_char) -> *mut SttEngine {
    match unsafe { load(asr_path, vad_path) } {
        Ok(mut models) => {
            models.set_threads(threads as usize);
            Box::into_raw(Box::new(SttEngine(models)))
        }
        Err(message) => {
            if !error.is_null() {
                unsafe { *error = into_c(message) };
            }
            ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn transcribe_audio(engine: *const SttEngine, pcm: *const f32, len: usize, langs: *const c_char) -> *mut c_char {
    let Some(engine) = (unsafe { engine.as_ref() }) else { return ptr::null_mut() };
    let audio = if pcm.is_null() || len == 0 { &[][..] } else { unsafe { slice::from_raw_parts(pcm, len) } };
    let langs = unsafe { str_arg(langs) }.unwrap_or("");
    let langs: Vec<&str> = langs.split(',').map(str::trim).filter(|l| !l.is_empty()).collect();
    let text = Transcription::new(&engine.0, audio, &langs, DEFAULT_BEAM).flatten().fold(String::new(), |mut text, word| {
        if !text.is_empty() && !word.join {
            text.push(' ');
        }
        text.push_str(&word.text);
        text
    });
    into_c(text)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn free_string(s: *mut c_char) {
    if !s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn free_engine(engine: *mut SttEngine) {
    if !engine.is_null() {
        drop(unsafe { Box::from_raw(engine) });
    }
}

unsafe fn load(asr_path: *const c_char, vad_path: *const c_char) -> Result<Models, String> {
    let read = |path: *const c_char| -> Result<Vec<u8>, String> {
        let path = unsafe { str_arg(path) }.ok_or("model path is null or not UTF-8")?;
        fs::read(path).map_err(|e| format!("{path}: {e}"))
    };
    let (asr, vad) = (read(asr_path)?, read(vad_path)?);
    Models::load(Files { asr: &asr, vad: &vad }).map_err(String::from)
}

unsafe fn str_arg<'a>(s: *const c_char) -> Option<&'a str> {
    if s.is_null() {
        return None;
    }
    unsafe { CStr::from_ptr(s) }.to_str().ok()
}

fn into_c(s: String) -> *mut c_char {
    CString::new(s.replace('\0', "")).unwrap_or_default().into_raw()
}
