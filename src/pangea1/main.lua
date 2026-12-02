-- pang: polish notation language
-- pang: linguaggio a notazione polacca
local pang_version = "028" -- versione
local language = nil -- "italian" -- lingua -- nil

if arg[1] == "italian" then
    language = "italian"
    table.remove(arg, 1)
end

local translate_italian = {
    ["pang version: "] = "pang versione: ",
    ["exit"] = "esci",
    ["print"] = "stampa",
    ["define_word"] = "definisci_parola",
    ["multiply"] = "moltiplica",
    ["argument"] = "argomento",
    ["do"] = "fai",
    ["end"] = "fine",
    ["set"] = "metti",
    ["get"] = "prendi",
    ["variable_set"] = "metti_variabile",
    ["variable_get"] = "prendi_variabile",
    ["caller_set"] = "metti_chiamante",
    ["caller_get"] = "prendi_chiamante",
    ["while"] = "mentre",
    ["not"] = "non",
    ["greater"] = "maggiore",
    ["if"] = "se",
    ["equal"] = "uguale",
    ["modulus"] = "modulo",
    ["string"] = "stringa",
    ["add"] = "somma",
    ["true"] = "vero",
    ["false"] = "falso",
    ["dont"] = "non_fare",
    ["pass"] = "passa",
    ["nil"] = "nullo",
    ["return"] = "ritorna",
    ["break"] = "interrompi",
    ["continue"] = "continua",
    ["else"] = "altrimenti",
    ["word:"] = "parola:",
    [" definition not found"] = " definizione non trovata",
    ["command_prompt"] = "richiesta_comandi",
    ["read_text"] = "leggi_testo",
    ["to_number"] = "numero_da_testo",
    ["repeat"] = "ripeti",
    ["conditional"] = "condizionale"
}
function tr(string) -- translate / traduci
    if language == "italian" then -- italiano supportato
        local traduced = translate_italian[string]
        if traduced == nil then
            print("can't translate: " .. string)
            return string
        end
        return traduced
    end
    return string
end
print(tr("pang version: ") .. pang_version)

local words = {}
local string_literals = {}

local file_directory_stack = {}

function path_is_absolute(path)
    return path:sub(1, 1) == "/" or string.match(path, "^[A-Za-z]:[\\/]") ~= nil
end

function path_dirname(path)
    local normalized = path:gsub("\\", "/")
    local dirname = normalized:match("^(.*)/[^/]*$")
    if dirname == nil or dirname == "" then
        return "."
    end
    return dirname
end

function path_join(base, name)
    if base == "" or base == "." then
        return name
    end
    if base:sub(-1) == "/" then
        return base .. name
    end
    return base .. "/" .. name
end

function resolve_words_file_name(file_name)
    if path_is_absolute(file_name) then
        return file_name
    end
    if #file_directory_stack == 0 then
        return file_name
    end
    return path_join(file_directory_stack[#file_directory_stack], file_name)
end

local word_definitions = {}

-- control-flow signals for return/break/continue (non-local jumps)
local function signal(kind, value)
    return { signal = kind, value = value }
end

local function is_signal(value, kind)
    return type(value) == "table" and value.signal == kind
end

-- print <printable>
function print_function(arguments)
    local value = evaluate_word(arguments[1])
    print(value)
    return value
end

-- read_text
function read_text_function()
    local text = io.read()
    if text == nil then
        return ""
    end
    return text
end

-- to_number <text>
function to_number_function(arguments)
    local value = evaluate_word(arguments[1])
    return tonumber(value)
end

-- add <number> <number>
function add_function(arguments)
    local first_number = evaluate_word(arguments[1])
    local second_number = evaluate_word(arguments[2])
    return first_number + second_number
end

-- multiply <number> <number>
function multiply_function(arguments)
    return evaluate_word(arguments[1]) * evaluate_word(arguments[2])
end

function true_function()
    return true
end
function false_function()
    return false
end

function nil_function()
    return nil
end
word_definitions[tr("nil")] = {0, nil_function}

-- if <condition> <if true> <if false>
function if_function(arguments)
    if evaluate_word(arguments[1]) then
        return evaluate_word(arguments[2])
    else
        return evaluate_word(arguments[3])
    end
end

-- else -> true (default clause for conditional)
function else_function()
    return true
end
word_definitions[tr("else")] = {0, else_function}

-- conditional { condition1 result1 condition2 result2 ... }
-- Returns the result whose condition is first truthy; nil if none.
function conditional_function(arguments)
    local i = arguments[1] + 1
    while words[i] ~= tr("end") and words[i] ~= nil do
        local test_len = phrase_length(i)
        local result_index = i + test_len
        if words[result_index] == tr("end") or words[result_index] == nil then
            break
        end
        if evaluate_word(i) then
            return evaluate_word(result_index)
        end
        i = result_index + phrase_length(result_index)
    end
    return nil
end
word_definitions[tr("conditional")] = {1, conditional_function}

-- while <condition> <body>
function while_function(arguments)
    while evaluate_word(arguments[1]) do
        local ok, result = pcall(evaluate_word, arguments[2])
        if not ok then
            if is_signal(result, "break") then
                return result.value
            elseif is_signal(result, "continue") then
                -- skip to next iteration
            else
                error(result)
            end
        end
    end
end

-- repeat <times_count> <deferred_code>
function repeat_function(arguments)
    local total = tonumber(evaluate_word(arguments[1]))
    if total == nil then
        return
    end

    local result
    for _ = 1, total do
        local ok, inner = pcall(evaluate_word, arguments[2])
        if not ok then
            if is_signal(inner, "break") then
                return inner.value
            elseif is_signal(inner, "continue") then
                -- skip to next iteration
            else
                error(inner)
            end
        else
            result = inner
        end
    end
    return result
end

-- return <value>
function return_function(arguments)
    error(signal("return", evaluate_word(arguments[1])))
end
word_definitions[tr("return")] = {1, return_function}

-- break <value>
function break_function(arguments)
    error(signal("break", evaluate_word(arguments[1])))
end
word_definitions[tr("break")] = {1, break_function}

-- continue
function continue_function()
    error(signal("continue"))
end
word_definitions[tr("continue")] = {0, continue_function}

-- not <boolean>
function not_function(arguments)
    return not evaluate_word(arguments[1])
end

-- equal <first to compare> <second to compare>
function equal_function(arguments)
    local first = evaluate_word(arguments[1])
    local second = evaluate_word(arguments[2])
    return first == second
end

-- local variables={}
local call_stack = {{}}

-- get <variable name>
function get_function(arguments)
    local variables = call_stack[#call_stack]
    local variable_name = evaluate_word(arguments[1])
    local returned_value = variables[variable_name]
    if returned_value == nil then
        print("nil returning from get_function()")
    end
    return returned_value
end

-- set <variable name> <value to set>
function set_function(arguments)
    local variables = call_stack[#call_stack]
    local variable_name = evaluate_word(arguments[1])
    local variable_value = evaluate_word(arguments[2])
    variables[variable_name] = variable_value
end

word_definitions[tr("set")] = {2, set_function}
word_definitions[tr("get")] = {1, get_function}

---------------------------------------

-- variable_get <namespace> <variable name>
function variable_get_function(arguments)
    local namespace = evaluate_word(arguments[1])
    local variable_name = evaluate_word(arguments[2])
    return namespace[variable_name]
end

-- variable_set <namespace> <variable name> <value to set>
function variable_set_function(arguments)
    local namespace = evaluate_word(arguments[1])
    local variable_name = evaluate_word(arguments[2])
    local variable_value = evaluate_word(arguments[3])
    namespace[variable_name] = variable_value
end

-- variable_
word_definitions[tr("variable_set")] = {3, variable_set_function}
word_definitions[tr("variable_get")] = {2, variable_get_function}

--
word_definitions["namespace"] = {
    0,
    function()
        return call_stack[#call_stack]
    end
}
-- modulus <dividend> <divisor>
function modulus_function(arguments)
    return evaluate_word(arguments[1]) % evaluate_word(arguments[2])
end
-- function lesser_than_or_equal_function(arguments)
--   return evaluate_word(arguments[1])<=evaluate_word(arguments[2])
-- end
-- greater <lesser> <greater>
function greater_function(arguments)
    return evaluate_word(arguments[1]) > evaluate_word(arguments[2])
end
-- local word_definitions
-- word_definitions={
word_definitions[tr("print")] = {1, print_function}
word_definitions[tr("read_text")] = {0, read_text_function}
word_definitions[tr("to_number")] = {1, to_number_function}
word_definitions[tr("add")] = {2, add_function}
word_definitions[tr("true")] = {0, true_function}
word_definitions[tr("false")] = {0, false_function}
word_definitions[tr("if")] = {3, if_function}
word_definitions[tr("while")] = {2, while_function}
word_definitions[tr("repeat")] = {2, repeat_function}
word_definitions[tr("not")] = {1, not_function}
word_definitions[tr("equal")] = {2, equal_function}

word_definitions[tr("modulus")] = {2, modulus_function}
word_definitions[tr("greater")] = {2, greater_function}
-- }

word_definitions[tr("multiply")] = {2, multiply_function}

function list_word_definitions_function()
    for word, word_definition in pairs(word_definitions) do
        io.write(word .. "<" .. word_definition[1] .. " ")
    end
    io.write("\n")
end
word_definitions["?"] = {0, list_word_definitions_function}

function phrase_length(word_index)
    local word = words[word_index]
    local length = 1
    if string_literals[word_index] then
        return 1
    end
    if word == tr("do") then
        while true do
            if words[word_index + length] == tr("end") or words[word_index + length] == nil then
                return length + 1
            end
            length = length + phrase_length(word_index + length)
        end
    end
    local number = tonumber(word)
    if number ~= nil then
        return 1
    end
    local word_definition = word_definitions[word]

    if word_definition == nil then
        return 1
    end

    local argument_length = word_definition[1]
    for _ = 1, argument_length do
        length = length + phrase_length(word_index + length)
    end
    return length
end

function evaluate_word(word_index)
    local returned_value
    local word = words[word_index]
    if string_literals[word_index] then
        return word
    end
    returned_value = tonumber(word)
    if returned_value ~= nil then
        return returned_value
    end
    local word_definition
    word_definition = word_definitions[word]
    if word == tr("do") then
        local do_word_index = word_index + 1
        local evaluated
        while words[do_word_index] ~= tr("end") and words[do_word_index] ~= nil do
            evaluated = evaluate_word(do_word_index)
            local current_phrase_length = phrase_length(do_word_index)
            do_word_index = do_word_index + current_phrase_length
        end
        return evaluated
    end
    if nil == word_definition then
        print(tr("word:") .. word .. tr(" definition not found"))
        return
    end
    local arguments = {}
    local arity, argument_word_index
    arity = word_definition[1]
    argument_word_index = word_index + 1
    for _ = 1, arity do
        table.insert(arguments, argument_word_index)
        argument_word_index = argument_word_index + phrase_length(argument_word_index)
    end
    returned_value = word_definition[2](arguments)
    return returned_value
end

function program_words(pn_program)
    local token = {}
    local quoted = {}
    local in_string = false
    local escaping = false
    local in_comment = false

    local function flush_token()
        if #token > 0 then
            local word = table.concat(token)
            token = {}
            if word:sub(1, 1) == "$" and #word > 1 then
                -- $name -> get "name"
                table.insert(words, tr("get"))
                table.insert(string_literals, false)
                table.insert(words, word:sub(2))
                table.insert(string_literals, true)
            elseif word:sub(1, 1) == "@" and #word > 1 then
                -- @index -> argument index
                table.insert(words, tr("argument"))
                table.insert(string_literals, false)
                table.insert(words, word:sub(2))
                table.insert(string_literals, false)
            elseif word:sub(-1) == "=" and #word > 1 then
                -- name= -> set "name"
                table.insert(words, tr("set"))
                table.insert(string_literals, false)
                table.insert(words, word:sub(1, -2))
                table.insert(string_literals, true)
            elseif word == "{" then
                -- { -> do
                table.insert(words, tr("do"))
                table.insert(string_literals, false)
            elseif word == "}" then
                -- } -> end
                table.insert(words, tr("end"))
                table.insert(string_literals, false)
            else
                table.insert(words, word)
                table.insert(string_literals, false)
            end
        end
    end

    local function flush_quoted()
        table.insert(words, table.concat(quoted))
        table.insert(string_literals, true)
        quoted = {}
    end

    local function append_escape(char)
        if char == '"' then
            table.insert(quoted, '"')
        elseif char == "\\" then
            table.insert(quoted, "\\")
        elseif char == "n" then
            table.insert(quoted, "\n")
        elseif char == "t" then
            table.insert(quoted, "\t")
        else
            error("invalid escape sequence: \\" .. char)
        end
    end

    for i = 1, #pn_program do
        local char = pn_program:sub(i, i)
        if in_comment then
            if char == "\n" then
                in_comment = false
            end
        elseif in_string then
            if escaping then
                append_escape(char)
                escaping = false
            elseif char == "\\" then
                escaping = true
            elseif char == '"' then
                flush_quoted()
                in_string = false
            else
                table.insert(quoted, char)
            end
        elseif char == "#" then
            flush_token()
            in_comment = true
        elseif string.match(char, "%s") then
            flush_token()
        elseif char == '"' then
            flush_token()
            in_string = true
        else
            table.insert(token, char)
        end
    end

    if escaping then
        error("unterminated escape sequence in string literal")
    end
    if in_string then
        error("unterminated string literal")
    end

    flush_token()
end

function execute_program(pn_program)
    pn_program = tr("do") .. " " .. pn_program .. " " .. tr("end")

    local words_to_add = #words

    program_words(pn_program)

    if #words == words_to_add then
        -- print("empty program")
        return
    end

    local ok, result = pcall(evaluate_word, 1 + words_to_add)
    if not ok then
        if is_signal(result, "return") then
            return
        elseif is_signal(result, "break") then
            error("break outside loop")
        elseif is_signal(result, "continue") then
            error("continue outside loop")
        else
            error(result)
        end
    end
end

-- ignore hashbang if present
function hashbang_remove(pn_program)
    function remove_first_line(text)
        i = string.find(text, "\n")
        return string.sub(text, i + 1)
    end
    if pn_program:sub(1, 1) == "#" then -- hasbang present
        pn_program = remove_first_line(pn_program)
    end
    return pn_program
end

function execute_words_file(file_name)
    local resolved_file_name = resolve_words_file_name(file_name)
    local file = io.open(resolved_file_name, "r")

    -- Keep compatibility with previous cwd-based lookup if relative include lookup fails.
    if file == nil and resolved_file_name ~= file_name then
        file = io.open(file_name, "r")
        if file ~= nil then
            resolved_file_name = file_name
        end
    end

    if file == nil then
        error("cannot open words file: " .. file_name)
    end

    local program = ""
    while true do
        local program_line = file:read()
        if program_line == nil then
            break
        end
        program = program .. program_line .. "\n"
    end

    file:close()

    -- ignore hashbang if present
    program = hashbang_remove(program)

    -- print(program)
    table.insert(file_directory_stack, path_dirname(resolved_file_name))
    local ok, runtime_error = pcall(execute_program, program)
    table.remove(file_directory_stack)
    if not ok then
        error(runtime_error)
    end
end

-- execute_words_file <filename>
function execute_words_file_function(arguments)
    local file_name = evaluate_word(arguments[1])
    execute_words_file(file_name)
end
word_definitions["!"] = {1, execute_words_file_function}

-- dont <skip this>
word_definitions[tr("dont")] = {
    1,
    function()
    end
}

-- pass (no-op)
word_definitions[tr("pass")] = {
    0,
    function()
    end
}

-- local call_stack={{}}
-- define_word <name> <arity> <action>
function define_word_function(arguments)
    local arity = evaluate_word(arguments[2])
    local word_function = function(word_arguments)
        local value_arguments = {}
        for argument_index, word_argument in pairs(word_arguments) do
            value_arguments[argument_index] = evaluate_word(word_argument)
        end

        local returned
        table.insert(call_stack, value_arguments)
        local ok, result = pcall(evaluate_word, arguments[3])
        table.remove(call_stack)
        if not ok then
            if is_signal(result, "return") then
                returned = result.value
            elseif is_signal(result, "break") then
                error("break outside loop")
            elseif is_signal(result, "continue") then
                error("continue outside loop")
            else
                error(result)
            end
        else
            returned = result
        end
        return returned
    end
    word_definitions[evaluate_word(arguments[1])] = {arity, word_function}
end
word_definitions[tr("define_word")] = {3, define_word_function}

-- argument <argument index>
function argument_function(arguments)
    local last = call_stack[#call_stack]
    local argument_index = evaluate_word(arguments[1])
    local returned = last[argument_index]
    return returned
end
word_definitions[tr("argument")] = {1, argument_function}

function read_execute_loop()
    while true do
        local program = io.read()
        if program == nil or program == tr("exit") then
            break
        end
        execute_program(program)
    end
end
word_definitions[tr("command_prompt")] = {0, read_execute_loop}

function increment_function(arguments)
    local variables = call_stack[#call_stack]
    local variable_name = evaluate_word(arguments[1]) -- evaluate_word(arguments[1])
    variables[variable_name] = variables[variable_name] + 1
    local return_value = variables[variable_name]
    return return_value
end

-- definition
translate_italian["increment"] = "incrementa"
word_definitions[tr("increment")] = {1, increment_function}

function main()
    print("? for help")
    local filename = arg[1]
    if filename ~= nil then
        if filename == "-" then
            read_execute_loop()
        else
            execute_words_file(filename)
            if arg[2] == "-" then
                read_execute_loop()
            end
        end
    else
        read_execute_loop()
    end
    print("bye")
end
main()
