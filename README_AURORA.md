# Meown для Аврора SDK

| Эмулятор | Пакет |
| --- | --- |
| Аврора SDK на Windows или другой машине Intel/AMD | `out/ru.arinapig.meown-0.1.3-1.x86_64.rpm` |
| Эмулятор Авроры на Mac с Apple Silicon | `out/ru.arinapig.meown-0.1.3-1.aarch64.rpm` |

В сборке для SDK все три мини-игры доступны с первой карты. Чтобы пройти сюжет до финала, соберите угощения в магазине, найдите украшения в домике и выиграйте в Cat.io. Домик и Cat.io до своих сюжетных этапов открываются в режиме тренировки. Игра сохраняет пройденные этапы, просмотренные диалоги и рекорды.

## Установка в эмуляторе на Windows

1. Запустите эмулятор `x86_64` из Аврора IDE.
2. Установите RPM в запущенный эмулятор. Из PowerShell откройте папку с пакетом и выполните команды, указав имя эмулятора из списка.
   ```powershell
   adt list
   adt deploy --keep-user-data --device "<имя эмулятора>" .\ru.arinapig.meown-0.1.3-1.x86_64.rpm
   ```
   С SDK на базе Build Engine также можно использовать `sfdk deploy --sdk` с выбранным эмулятором. Для установки через интерфейс скопируйте RPM в `Documents` эмулятора с помощью SSH-ключа SDK, откройте его в приложении «Файлы» и нажмите «Установить».
3. Откройте **Meown** по значку на экране приложений Авроры.

[Документация ADT](https://developer.auroraos.ru/doc/5.2.1/sdk/tools/adt) · [Развёртывание через sfdk](https://developer.auroraos.ru/doc/5.1.7/sdk/app_development/build/build_engine/sfdk) · [Копирование RPM в эмулятор](https://developer.auroraos.ru/doc/sdk/app_development/build/build_engine/cli_emulator_device) · [Установка пакета через «Файлы»](https://developer.auroraos.ru/doc/5.1.3/sdk/app_development/packaging/package_installation)

## Повторная сборка RPM

В среде Aurora Build Tools запустите команды из корня проекта. Для подписи положите штатные тестовые `regular_key.pem` и `regular_cert.pem` из SDK в `certs/` или передайте их пути через `SIGN_KEY` и `SIGN_CERT`. Скрипт сохраняет подписанные и проверенные пакеты в `out/`.

```sh
sh ci/build_rpm.sh 0.1.3 aarch64
```

Скрипт экспортирует PCK пресетом **Aurora SDK**. Для `x86_64` соберите шаблон из [исходников порта Godot 4.7.2 для Авроры](https://github.com/savegame/godot/releases/tag/4.7.2-auroraos1) внутри Aurora Build Tools с GCC и SCons 4.10.1. Запустите SCons из корня исходников движка.

```sh
scons platform=linuxbsd auroraos=yes target=template_release arch=x86_64 \
    vulkan=no speechd=no fontconfig=no use_sowrap=yes optimize=none scu_build=yes lto=none \
    disable_path_overrides=no \
    'linkflags=-Wl,--no-as-needed -ldbus-1 -Wl,--as-needed,--export-dynamic-symbol=main' -j6
```

Затем из корня Meown укажите путь к собранному шаблону или поместите его в `build/aurora-sdk-tools/auroraos_release.x86_64`.

```sh
AURORA_X86_64_TEMPLATE=/путь/к/godot.linuxbsd.template_release.x86_64 \
    sh ci/build_rpm.sh 0.1.3 x86_64
```

Ручной workflow GitVerse собирает пакеты для `aarch64` и `armv7hl`.
