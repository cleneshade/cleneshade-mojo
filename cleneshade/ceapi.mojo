from python import Python
from os import path

struct CleneshadeAPI:
    var variables: Dict[String, String]
    var external_keywords: Dict[String, PyObject]
    var core_keywords: List[String]
    var current_file: String
    var current_class: String
    var re: PyObject

    fn __init__(inout self) raises:
        self.variables = Dict[String, String]()
        self.external_keywords = Dict[String, PyObject]()
        self.core_keywords = List[String]('conf', 'public', 'class', 'printf', 'if', 'for', 'import')
        self.current_file = ""
        self.current_class = "Main"
        self.re = Python.import_module("re")

    fn throw_error(self, error_type: String, message: String, line_num: Int = 0) raises:
        var loc: String = "(" + self.current_class + ")"
        if line_num > 0:
            loc = "line " + str(line_num)
        
        print("./" + path.basename(self.current_file), loc)
        print(error_type + ": " + message)
        # In Mojo, we raise an error rather than sys.exit(1) to be safe
        raise Error("Cleneshade Execution Halted")

    fn load_module(inout self, module_path: String) raises:
        var py_importlib = Python.import_module("importlib.util")
        var py_os = Python.import_module("os")
        
        var module_name: String = ""
        var file_path: String = ""
        
        if "." in module_path:
            module_name = module_path.split(".")[-1]
            file_path = module_path.replace(".", "/") + ".py"
        else:
            module_name = module_path
            file_path = module_path + ".py"

        if not py_os.path.exists(file_path):
            return

        var spec = py_importlib.spec_from_file_location(module_name, file_path)
        var mod = py_importlib.module_from_spec(spec)
        spec.loader.exec_module(mod)
        
        var members = Python.getattr(mod, "__dict__")
        for key in members:
            var attr = Python.getattr(mod, key)
            if Python.callable(attr) and not str(key).startswith("__"):
                self.external_keywords[module_path + "." + str(key)] = attr

    fn process_line(inout self, line: String, line_num: Int) raises:
        var clean_line = line.strip()
        if not clean_line or clean_line == "{" or clean_line == "}":
            return

        # --- 1. CLASS TRACKING ---
        if "class" in clean_line:
            var match = self.re.search(r'class\s*\((.*?)\)', clean_line)
            if match:
                self.current_class = str(match.group(1)).replace("Send ", "").strip()
            return

        # --- 2. CONF ---
        var conf_match = self.re.search(r'conf\s*\((.*?)\)\s*as\s*\("(.*?)"\)', clean_line)
        if conf_match:
            self.variables[str(conf_match.group(1)).strip()] = str(conf_match.group(2))
            return

        # --- 3. PRINTF ---
        if clean_line.startswith("printf"):
            var match = self.re.search(r'printf\s*\(\s*(.*?)\s*\)', clean_line)
            if match:
                var raw_val = str(match.group(1)).strip()
                if raw_val.startswith('"') and raw_val.endswith('"'):
                    print(raw_val.strip('"'))
                elif raw_val in self.variables:
                    print(self.variables[raw_val])
                else:
                    self.throw_error("Null", "'" + raw_val + "' is not defined.", line_num)
            return

        # --- 4. MODULE CALLS ---
        for key in self.external_keywords:
            if clean_line.startswith(key):
                var arg_match = self.re.search(r'\((.*?)\)', clean_line)
                var py_args = Python.list()
                
                if arg_match and str(arg_match.group(1)).strip():
                    var raw_args = str(arg_match.group(1)).split(",")
                    for arg in raw_args:
                        var clean_arg = arg.strip()
                        if clean_arg in self.variables:
                            py_args.append(self.variables[clean_arg])
                        else:
                            py_args.append(clean_arg.strip('"'))
                
                self.external_keywords[key](*py_args)
                return

    fn translate_and_run(inout self, file_path: String) raises:
        self.current_file = file_path
        with open(file_path, "r") as f:
            var lines = f.read().split("\n")
            self._execute_lines(lines)

    fn _execute_lines(inout self, lines: List[String]) raises:
        # Standard loop logic translated to Mojo
        var i: Int = 0
        while i < len(lines):
            var line = lines[i].strip()
            if line.startswith("import "):
                self.load_module(line.replace("import ", "").strip())
            else:
                self.process_line(line, i + 1)
            i += 1
