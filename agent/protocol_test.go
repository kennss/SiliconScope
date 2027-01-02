//
//  File:      protocol_test.go
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Holds the Go side of the published Fleet protocol to docs/fleet-protocol.schema.json:
//             every field this agent can send is in the schema, with its type, and is required there
//             only when it is always sent.
//  Notes:     Reads the types, not a sample, so a field that this machine doesn't report is checked
//             too. The Swift types are held to the same file by FleetProtocolTests.swift. The schema
//             is outside this Go module: where only the module was downloaded, the test is skipped.
//
package main

import (
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"reflect"
	"slices"
	"strings"
	"testing"
)

type schemaNode struct {
	Ref        string                `json:"$ref"`
	Type       string                `json:"type"`
	Items      *schemaNode           `json:"items"`
	Required   []string              `json:"required"`
	Properties map[string]schemaNode `json:"properties"`
	Defs       map[string]schemaNode `json:"$defs"`
}

// sentByGoOnly are fields this agent always sends and a Mac may not, so the schema can't require them.
var sentByGoOnly = []string{"machine.disks"}

func TestTypesFitThePublishedSchema(t *testing.T) {
	data, err := os.ReadFile("../docs/fleet-protocol.schema.json")
	if errors.Is(err, fs.ErrNotExist) {
		t.Skip("the schema is not part of this module")
	}
	if err != nil {
		t.Fatal(err)
	}
	var root schemaNode
	if err := json.Unmarshal(data, &root); err != nil {
		t.Fatal(err)
	}
	checkType(t, root, root, reflect.TypeOf(served{}), "machine")
}

func checkType(t *testing.T, root, s schemaNode, typ reflect.Type, path string) {
	t.Helper()
	for typ.Kind() == reflect.Pointer {
		typ = typ.Elem()
	}
	if s.Ref != "" {
		name := s.Ref[strings.LastIndex(s.Ref, "/")+1:]
		def, ok := root.Defs[name]
		if !ok {
			t.Errorf("%s: no definition of %q", path, name)
			return
		}
		s = def
	}
	want := ""
	switch typ.Kind() {
	case reflect.Struct:
		want = "object"
	case reflect.Slice:
		want = "array"
	case reflect.String:
		want = "string"
	case reflect.Bool:
		want = "boolean"
	case reflect.Int, reflect.Int64:
		want = "integer"
	case reflect.Float64:
		want = "number"
	}
	if s.Type != want {
		t.Errorf("%s: the schema says %q, the agent sends %q", path, s.Type, want)
		return
	}
	switch want {
	case "array":
		checkType(t, root, *s.Items, typ.Elem(), path)
	case "object":
		checkFields(t, root, s, typ, path)
	}
}

func checkFields(t *testing.T, root, s schemaNode, typ reflect.Type, path string) {
	t.Helper()
	for i := range typ.NumField() {
		f := typ.Field(i)
		tag := f.Tag.Get("json")
		if f.Anonymous && tag == "" { // embedded: its fields are sent as this object's own
			checkFields(t, root, s, f.Type, path)
			continue
		}
		name, options, _ := strings.Cut(tag, ",")
		at := path + "." + name
		p, ok := s.Properties[name]
		if !ok {
			t.Errorf("%s: not in the schema", at)
			continue
		}
		always := !strings.Contains(options, "omitempty")
		if required := slices.Contains(s.Required, name); required != always && !slices.Contains(sentByGoOnly, at) {
			t.Errorf("%s: always sent is %v, required in the schema is %v", at, always, required)
		}
		checkType(t, root, p, f.Type, at)
	}
}
