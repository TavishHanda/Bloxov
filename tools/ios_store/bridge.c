// The App Store in the iPhone app: Godot's side (Store.swift is Apple's). It gives scripts one class, BloxovStoreKit, with
// two methods that pass JSON texts:
//   ask(text)       something for the store to do
//   answer() -> ""  what the store has said since, one text per call ("" = nothing more)
// scripts/phone_store.gd uses it and lists the texts. Built by tools/ios_store/build.sh. gdextension_interface.h comes from
// `godot --dump-gdextension-interface` (4.7.2; Godot's MIT licence).

#include "gdextension_interface.h"
#include <stdlib.h>
#include <string.h>

void bloxov_store_ask(const char *text);
char *bloxov_store_answer(void); // (freed here; NULL = nothing)

typedef struct { void *data; } Name;   // (StringName and String: one pointer each)
typedef struct { void *data; } Text;

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionInterfaceStringNewWithUtf8Chars text_new;
static GDExtensionInterfaceStringToUtf8Chars text_read;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister;
static GDExtensionTypeFromVariantConstructorFunc text_from_variant;
static GDExtensionVariantFromTypeConstructorFunc variant_from_text;
static GDExtensionPtrDestructor text_free;
static Name class_name, parent_name, no_name;
static int here; // (instances need an address, not any data)

static void ask(GDExtensionConstStringPtr text) {
	GDExtensionInt length = text_read(text, NULL, 0);
	char *bytes = malloc((size_t)length + 1);
	text_read(text, bytes, length);
	bytes[length] = 0;
	bloxov_store_ask(bytes);
	free(bytes);
}

static void answer(GDExtensionUninitializedStringPtr into) {
	char *bytes = bloxov_store_answer();
	text_new(into, bytes ? bytes : "");
	free(bytes);
}

static void ask_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args,
		GDExtensionInt count, GDExtensionVariantPtr out, GDExtensionCallError *error) {
	if (count != 1) {
		error->error = count < 1 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = 1;
		return;
	}
	Text text;
	text_from_variant(&text, (GDExtensionVariantPtr)args[0]); // (converts: Godot has checked that it's a String)
	ask(&text);
	text_free(&text);
}

static void ask_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr out) {
	ask(args[0]);
}

static void answer_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args,
		GDExtensionInt count, GDExtensionVariantPtr out, GDExtensionCallError *error) {
	Text text;
	answer(&text);
	variant_from_text(out, &text);
	text_free(&text);
}

static void answer_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr out) {
	text_free(out);
	answer(out);
}

static GDExtensionObjectPtr create(void *data, GDExtensionBool notify) {
	GDExtensionObjectPtr object = construct(&parent_name);
	set_instance(object, &class_name, &here);
	return object;
}

static void destroy(void *data, GDExtensionClassInstancePtr self) {}

static void start(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	GDExtensionInterfaceGetProcAddress get = (GDExtensionInterfaceGetProcAddress)data;
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	text_new = (GDExtensionInterfaceStringNewWithUtf8Chars)get("string_new_with_utf8_chars");
	text_read = (GDExtensionInterfaceStringToUtf8Chars)get("string_to_utf8_chars");
	construct = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
	unregister = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	text_from_variant = ((GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	variant_from_text = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	text_free = ((GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	GDExtensionInterfaceClassdbRegisterExtensionClass4 add_class =
			(GDExtensionInterfaceClassdbRegisterExtensionClass4)get("classdb_register_extension_class4");
	GDExtensionInterfaceClassdbRegisterExtensionClassMethod add_method =
			(GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");

	name_new(&class_name, "BloxovStoreKit", 1);
	name_new(&parent_name, "Object", 1);
	name_new(&no_name, "", 1);
	GDExtensionClassCreationInfo4 info;
	memset(&info, 0, sizeof info);
	info.is_exposed = 1;
	info.create_instance_func = create;
	info.free_instance_func = destroy;
	add_class(library, &class_name, &parent_name, &info);

	Name ask_name, answer_name, argument_name;
	name_new(&ask_name, "ask", 1);
	name_new(&answer_name, "answer", 1);
	name_new(&argument_name, "text", 1);
	Text no_hint;
	text_new(&no_hint, "");
	GDExtensionPropertyInfo text_info = { GDEXTENSION_VARIANT_TYPE_STRING, &argument_name, &no_name, 0, &no_hint, 6 };
	GDExtensionClassMethodArgumentMetadata plain = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	GDExtensionClassMethodInfo method;
	memset(&method, 0, sizeof method);
	method.name = &ask_name;
	method.call_func = ask_call;
	method.ptrcall_func = ask_ptrcall;
	method.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	method.argument_count = 1;
	method.arguments_info = &text_info;
	method.arguments_metadata = &plain;
	add_method(library, &class_name, &method);
	memset(&method, 0, sizeof method);
	method.name = &answer_name;
	method.call_func = answer_call;
	method.ptrcall_func = answer_ptrcall;
	method.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	method.has_return_value = 1;
	method.return_value_info = &text_info;
	method.return_value_metadata = plain;
	add_method(library, &class_name, &method);
	text_free(&no_hint);
}

static void stop(void *data, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE) {
		unregister(library, &class_name);
	}
}

__attribute__((visibility("default")))
GDExtensionBool bloxov_store_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	library = lib;
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->userdata = (void *)get;
	init->initialize = start;
	init->deinitialize = stop;
	return 1;
}
