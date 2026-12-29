use aes::Aes256;
use block_modes::block_padding::Pkcs7;
use block_modes::{BlockMode, Ecb};

type AesEcb = Ecb<Aes256, Pkcs7>;

const JM_SECRET: &str = "185Hcomic3PAPP7R";
const JM_SECRET_LEGACY: &str = "18comicAPPContent";

const HOST_LIST_SECRET: &str = "diosfjckwpqpdfjkvnqQjsik";

fn md5_hex(data: &str) -> String {
    hex::encode(md5::compute(data.as_bytes()).0)
}

pub(crate) fn sign_token(time: i64) -> String {
    md5_hex(&format!("{}{}", time, JM_SECRET))
}

pub(crate) fn decrypt_jm(data: &str, time: i64) -> anyhow::Result<String> {
    decrypt_response(data, time, "")
}

pub(crate) fn decrypt_response(data: &str, time: i64, path: &str) -> anyhow::Result<String> {
    let ad = path.contains("ad_content_all") || path.contains("advertise_all");
    let secrets = [JM_SECRET, JM_SECRET_LEGACY];
    let mut last_error = None;
    for secret in secrets {
        let key = if ad {
            md5_hex(secret)
        } else {
            md5_hex(&format!("{}{}", time, secret))
        };
        match decrypt_aes_ecb_base64(data, key.as_bytes()) {
            Ok(text) => return Ok(text),
            Err(err) => last_error = Some(err),
        }
    }
    Err(last_error.unwrap_or_else(|| anyhow::anyhow!("解密失败")))
}

pub fn normalize_host(raw: &str) -> String {
    let mut host = raw.trim();
    if let Some(rest) = host.strip_prefix("https://") {
        host = rest;
    } else if let Some(rest) = host.strip_prefix("http://") {
        host = rest;
    }
    host = host.trim_start_matches('/');
    host = host.split('/').next().unwrap_or("");
    host.trim().trim_end_matches('.').to_string()
}

pub(crate) fn decrypt_host_list(data: &str) -> anyhow::Result<Vec<String>> {
    let data = data.trim().trim_start_matches('\u{feff}');
    let key = hex::encode(md5::compute(HOST_LIST_SECRET.as_bytes()).0);
    let text = decrypt_aes_ecb_base64(data, key.as_bytes())?;
    let json: serde_json::Value = serde_json::from_str(&text)?;
    let server = json
        .get("Server")
        .and_then(|value| value.as_array())
        .ok_or_else(|| anyhow::anyhow!("主机列表缺少 Server"))?;
    let mut hosts = Vec::new();
    for item in server {
        let Some(raw) = item.as_str() else {
            continue;
        };
        let host = normalize_host(raw);
        if host.is_empty() || hosts.iter().any(|item| item == &host) {
            continue;
        }
        hosts.push(host);
    }
    Ok(hosts)
}

fn decrypt_aes_ecb_base64(data: &str, key: &[u8]) -> anyhow::Result<String> {
    let data = base64::decode(data)?;
    let data = aes_decrypt_ecb(data, key)?;
    let data = std::str::from_utf8(data.as_slice())?;
    Ok(data.to_string())
}

fn aes_decrypt_ecb(data: Vec<u8>, key: &[u8]) -> anyhow::Result<Vec<u8>> {
    Ok(AesEcb::new_from_slices(key, "".as_bytes())?.decrypt_vec(data.as_slice())?)
}

#[cfg(test)]
mod tests {
    use super::decrypt_host_list;

    #[test]
    fn decrypt_backup_host_list() {
        let cipher = "\u{feff}X+bnzYIcwF6C7Rd3T7njPM0aeKgOoB+o/+lwS/klMzdv/yrVPk0UikahXv/MGxHqaSCwOCfGQjX0QpMpSxvr4+vsg/4ohUY8jspsJ7gSoQU5ANBMM99J2WtKxGgIBLq9PjCaS/34KK9HSiLJdaXz40oGSEHkBl8L0tTfPRC+dmPlp2CJ/97anZkSqForX+hTFgVoS0BZl/gXUQdF2njjAjgJwg13qbTJd3QB0CExaztlrC1Z1QGhXNjxM0Zk5v8i8JoPtTe7LWW55r96oLJrDOG60uspZxlV+Jp3FOdRXFH++Mann1Vo88iv9kbTa1f1FkaUCEgPpxNKmnCpnNUhNgCZExIlg7RcQQ6Ru+ys1D4+GAhA3Z1gUDMsYIit/bD8H30ZoBip59iW0Nx4haPYM5Pb9GyYRAkIJfQRP46w1JQXMPir0MCxMnvFahb0xzOULRx+WBrOe/oMKD1Dsohhxw==";
        let hosts = decrypt_host_list(cipher).unwrap();
        assert_eq!(
            hosts,
            vec![
                "www.cdnaspa.vip",
                "www.cdnaspa.club",
                "www.cdnplaystation6.vip",
                "www.cdnplaystation6.cc",
            ]
        );
    }
}

/// FROM STRING 并打印出错的位置
pub fn from_str<T: for<'de> serde::Deserialize<'de>>(json: &str) -> anyhow::Result<T> {
    Ok(serde_path_to_error::deserialize(
        &mut serde_json::Deserializer::from_str(json),
    )?)
}
