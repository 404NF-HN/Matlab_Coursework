function sci_calc
% 科学计算器
%   功能：四则运算、三角函数（含反三角）、指数运算、幂方运算、对数运算，
%         以及 1/x、开方、阶乘、百分号、记忆键和 Deg/Rad 切换。
%   键盘：数字 0-9、+ - * / % ( ) . ^，回车（=）、退格（删除）、Esc（清零）。
%         注：键盘 % 与界面 % 键同为"百分号"，不是取余。
%   运行：在命令行窗口输入  sci_calc  回车，点一下窗口即可用键盘输入。
%
%   说明：界面用 uifigure + uigridlayout 程序化搭建，不依赖 .mlapp 或 .fig，
%         因此全部逻辑都在本文件中，便于阅读和提交。

% ---------------- 状态变量 ----------------
expr    = '';      % 内部表达式，运算符统一用 ASCII 的 + - * / ^
mem     = 0;       % 记忆寄存器的值
deg     = true;    % 角度模式：true 表示"度"，false 表示"弧度"
inv     = false;   % 反函数开关（Inv）
showErr = false;   % 当前是否显示错误提示
justEq  = false;   % 是否刚刚按过等号

% ---------------- 界面框架 ----------------
fig = uifigure('Name', '科学计算器', ...
               'Position', [520 180 470 580], ...
               'Color', [0.95 0.95 0.96], ...
               'Resize', 'off');

g = uigridlayout(fig, [7 7]);
g.RowHeight     = {90, '1x', '1x', '1x', '1x', '1x', '1x'};
g.ColumnWidth   = repmat({'1x'}, 1, 7);
g.Padding       = [14 14 14 14];
g.RowSpacing    = 7;
g.ColumnSpacing = 7;
g.BackgroundColor = [0.95 0.95 0.96];

% 显示屏
d = uieditfield(g, 'text', ...
    'Editable', 'off', ...
    'HorizontalAlignment', 'right', ...
    'FontSize', 24, ...
    'FontWeight', 'bold', ...
    'BackgroundColor', [1 1 1], ...
    'FontColor', [0 0 0], ...
    'Value', '0');
d.Layout.Row    = 1;
d.Layout.Column = [1 7];

% ---------------- 按键表 ----------------
% 每行：显示文本, 动作代码, 行号, 列号
KEY = {
    '(',  'lparen', 2, 1;   ')',   'rparen', 2, 2;   '1/x', 'recip', 2, 3;
    'MC', 'mc',     2, 4;   'M+',  'mp',     2, 5;   'M−',  'mm',    2, 6;
    'MR', 'mr',     2, 7;

    'x²', 'sq',     3, 1;   'x³',  'cube',   3, 2;   'x^y', 'pow',   3, 3;
    'C',  'clear',  3, 4;   '÷',   'div',    3, 5;   '×',   'mul',   3, 6;
    '⌫',  'back',   3, 7;

    'x!', 'fact',   4, 1;   '√',   'sqrt',   4, 2;   '∛',   'cbrt',  4, 3;
    '7',  'd7',     4, 4;   '8',   'd8',     4, 5;   '9',   'd9',    4, 6;
    '−',  'minus',  4, 7;

    'e',  'e',      5, 1;   'ln',  'ln',     5, 2;   'lg',  'lg',    5, 3;
    '4',  'd4',     5, 4;   '5',   'd5',     5, 5;   '6',   'd6',    5, 6;
    '+',  'plus',   5, 7;

    'sin', 'sin',   6, 1;   'cos', 'cos',    6, 2;   'tan', 'tan',   6, 3;
    '1',   'd1',    6, 4;   '2',   'd2',     6, 5;   '3',   'd3',    6, 6;
    '=',   'eq',    6, 7;                            % 跨第 6、7 两行

    'Inv', 'inv',   7, 1;   'Deg', 'deg',    7, 2;   'π',   'pi',    7, 3;
    '%',   'pct',   7, 4;   '0',   'd0',     7, 5;   '.',   'dot',   7, 6
};

H = struct();   % 保存需要在运行中改变外观的按钮句柄

for i = 1:size(KEY, 1)
    act = KEY{i, 2};
    b = uibutton(g, 'push', ...
        'Text', KEY{i, 1}, ...
        'FontSize', 15, ...
        'BackgroundColor', [1 1 1], ...
        'FontColor', [0.10 0.10 0.10], ...
        'ButtonPushedFcn', @(src, evt) btnPress(act));
    b.Layout.Row    = KEY{i, 3};
    b.Layout.Column = KEY{i, 4};

    switch act
        case 'eq'                    % 等号键跨两行，用醒目颜色
            b.Layout.Row      = [6 7];
            b.FontSize        = 20;
            b.FontWeight      = 'bold';
            b.BackgroundColor = [0.16 0.44 0.90];
            b.FontColor       = [1 1 1];
        case 'clear'
            b.BackgroundColor = [0.98 0.82 0.82];
            b.FontColor       = [0.45 0 0];
        case {'sin', 'cos', 'tan', 'ln', 'lg'}
            H.(act) = b;             % 需要随 Inv 切换文字
        case 'deg'
            H.deg = b;
        case 'inv'
            H.inv = b;
    end
end

refresh();   % 初始化显示

% 键盘输入：数字、+ - * / % ( ) . ^ 及回车、退格、Esc
% 注意：uifigure 的按键事件不会从子控件冒泡到窗口，且按钮没有 KeyPressFcn，
%       因此只挂 KeyPressFcn 时，一旦某按钮获得焦点，按键就收不到。
%       这里只用 WindowKeyPressFcn：它在"窗口或任意子控件有焦点"时都会触发，
%       一条通路覆盖全部情况。
%       （实测：KeyPressFcn 与 WindowKeyPressFcn 同时设置时两者都会触发，
%         会导致一次按键输入两个字符，故不能再同时设置。）
fig.WindowKeyPressFcn = @(src, evt) onKeyPress(src, evt);

% ================= 以下是回调与界面逻辑（嵌套函数） =================

    function btnPress(act)
        % 鼠标点按钮：先执行动作，再把焦点交还窗口，
        % 否则焦点留在按钮上，键盘按键会收不到
        onKey(act);
        try
            focus(fig);
        catch
            % 个别版本不支持对窗口调用 focus，忽略即可
        end
    end

    function onKeyPress(src, evt)
        % 把键盘按键翻译成与界面按键相同的动作，复用 onKey 的处理逻辑
        k = evt.Key;

        % 特殊键优先处理
        switch k
            case 'backspace'
                onKey('back');
                return
            case 'escape'
                onKey('clear');
                return
            case 'return'
                onKey('eq');
                return
        end

        c = evt.Character;
        if isempty(c)
            % 少数情况下只给 Key 不给 Character
            switch k
                case 'multiply',  c = '*';
                case 'add',       c = '+';
                case 'subtract',  c = '-';
                case 'divide',    c = '/';
                case 'decimal',   c = '.';
                case 'equal',     c = '=';
                otherwise
                    return
            end
        end

        switch c
            case {'0','1','2','3','4','5','6','7','8','9'}
                onKey(['d' c]);
            case '.'
                onKey('dot');
            case '+'
                onKey('plus');
            case '-'
                onKey('minus');
            case '*'
                onKey('mul');
            case '/'
                onKey('div');
            case '^'
                onKey('pow');
            case '%'
                onKey('pct');
            case '('
                onKey('lparen');
            case ')'
                onKey('rparen');
            case '='
                onKey('eq');
            otherwise
                % 其余按键忽略
        end
    end

    function onKey(act)
        % 按任意键都先清掉错误提示
        if showErr
            showErr = false;
        end

        switch act
            % ---- 数字与小数点 ----
            case {'d0','d1','d2','d3','d4','d5','d6','d7','d8','d9'}
                onDigit(act(2));
            case 'dot'
                onDigit('.');

            % ---- 运算符 ----
            case 'plus'
                onOp('+');
            case 'minus'
                onOp('-');
            case 'mul'
                onOp('*');
            case 'div'
                onOp('/');
            case 'pow'
                onOp('^');

            % ---- 括号 ----
            case 'lparen'
                appendText('(');
            case 'rparen'
                appendText(')');

            % ---- 三角函数（Inv 时切换为反三角） ----
            case 'sin'
                if inv, appendFunc('asin('); else, appendFunc('sin(');  end
            case 'cos'
                if inv, appendFunc('acos('); else, appendFunc('cos(');  end
            case 'tan'
                if inv, appendFunc('atan('); else, appendFunc('tan(');  end

            % ---- 对数与指数（Inv 时 ln→e^x、lg→10^x） ----
            case 'ln'
                if inv, appendFunc('exp(');  else, appendFunc('ln(');   end
            case 'lg'
                if inv, appendFunc('10^(');  else, appendFunc('lg(');   end

            % ---- 常数 ----
            case 'e'
                appendConst('e');
            case 'pi'
                appendConst('pi');

            % ---- 一元运算 ----
            case {'sq','cube','recip','sqrt','cbrt','fact','pct'}
                onUnary(act);

            % ---- 控制 ----
            case 'eq'
                onEquals();
            case 'clear'
                onClear();
            case 'back'
                onBack();

            % ---- 记忆 ----
            case {'mc','mp','mm','mr'}
                onMemory(act);

            % ---- 模式 ----
            case 'inv'
                onInv();
            case 'deg'
                onDeg();
        end
    end

% ------------------- 输入与显示 -------------------

    function onDigit(ch)
        if justEq
            expr   = '';
            justEq = false;
        end

        if strcmp(ch, '.')
            if isempty(expr)
                expr = '0';
            else
                % 当前数字段里已经有小数点就不再接受
                k = numel(expr);
                while k >= 1 && (isdig(expr(k)) || expr(k) == '.')
                    k = k - 1;
                end
                seg = expr(k+1:end);
                if any(seg == '.')
                    return
                end
            end
        end

        expr = [expr ch];
        refresh();
    end

    function onOp(op)
        if justEq
            justEq = false;          % 结果后面接着算，保留 expr
        end
        if isempty(expr)
            if strcmp(op, '-')       % 允许以负号开头
                expr = '-';
                refresh();
            end
            return
        end
        % 连续按运算符时，用新的替换末尾那个，避免出现 "2+-"
        while ~isempty(expr) && any(expr(end) == '+-*/^')
            expr = expr(1:end-1);
        end
        if isempty(expr)
            if strcmp(op, '-')
                expr = '-';
            end
            refresh();
            return
        end
        expr = [expr op];
        refresh();
    end

    function appendText(t)
        if justEq
            expr   = '';
            justEq = false;
        end
        expr = [expr t];
        refresh();
    end

    function appendFunc(nm)
        if justEq
            expr   = '';
            justEq = false;
        end
        % 数字后面直接接函数，自动补乘号：2sin(30) -> 2*sin(30)
        if ~isempty(expr) && (isdig(expr(end)) || expr(end) == ')' || expr(end) == '.')
            expr = [expr '*'];
        end
        expr = [expr nm];
        refresh();
    end

    function appendConst(c)
        if justEq
            expr   = '';
            justEq = false;
        end
        if ~isempty(expr) && (isdig(expr(end)) || expr(end) == ')' || expr(end) == '.')
            expr = [expr '*'];
        end
        expr = [expr c];
        refresh();
    end

    function onClear()
        expr    = '';
        justEq  = false;
        showErr = false;
        refresh();
    end

    function onBack()
        if isempty(expr)
            return
        end
        % 以函数名结尾时整个删掉，否则只删一个字符
        names = {'log10(', 'asin(', 'acos(', 'atan(', 'sqrt(', 'cbrt(', ...
                 '10^(', 'sin(', 'cos(', 'tan(', 'exp(', 'ln(', 'lg('};
        for k = 1:numel(names)
            n = numel(names{k});
            if numel(expr) >= n && strcmp(expr(end-n+1:end), names{k})
                expr = expr(1:end-n);
                refresh();
                return
            end
        end
        expr = expr(1:end-1);
        refresh();
    end

% ------------------- 求值与一元运算 -------------------

    function onEquals()
        if isempty(expr)
            return
        end
        try
            v = evalExpr(expr, deg);
            if ~isreal(v) || ~isfinite(v)
                error('结果无效');
            end
            expr   = fmt(v);
            justEq = true;
        catch
            expr    = '';
            showErr = true;
        end
        refresh();
    end

    function onUnary(kind)
        try
            if isempty(expr)
                v = 0;
            else
                v = evalExpr(expr, deg);
            end
            switch kind
                case 'sq'
                    v = v ^ 2;
                case 'cube'
                    v = v ^ 3;
                case 'recip'
                    if v == 0
                        error('除数为零');
                    end
                    v = 1 / v;
                case 'sqrt'
                    if v < 0
                        error('负数不能开平方');
                    end
                    v = sqrt(v);
                case 'cbrt'
                    v = nthroot(v, 3);
                case 'fact'
                    v = myFactorial(v);
                case 'pct'
                    v = v / 100;
            end
            if ~isreal(v) || ~isfinite(v)
                error('结果无效');
            end
            expr   = fmt(v);
            justEq = true;
        catch
            expr    = '';
            showErr = true;
        end
        refresh();
    end

% ------------------- 记忆功能 -------------------

    function onMemory(kind)
        switch kind
            case 'mc'
                mem = 0;
            case 'mp'
                mem = mem + safeVal();
            case 'mm'
                mem = mem - safeVal();
            case 'mr'
                if justEq
                    expr = fmt(mem);
                else
                    if ~isempty(expr) && (isdig(expr(end)) || expr(end) == ')')
                        expr = [expr '*'];
                    end
                    expr = [expr fmt(mem)];
                end
                justEq = false;
        end
        refresh();
    end

    function v = safeVal()
        % 当前表达式的值，出错时按 0 处理
        try
            if isempty(expr)
                v = 0;
            else
                v = evalExpr(expr, deg);
            end
        catch
            v = 0;
        end
    end

% ------------------- 模式切换 -------------------

    function onInv()
        inv = ~inv;
        if inv
            H.sin.Text = 'sin⁻¹';
            H.cos.Text = 'cos⁻¹';
            H.tan.Text = 'tan⁻¹';
            H.ln.Text  = 'eˣ';
            H.lg.Text  = '10ˣ';
            H.inv.BackgroundColor = [0.80 0.88 1.00];
        else
            H.sin.Text = 'sin';
            H.cos.Text = 'cos';
            H.tan.Text = 'tan';
            H.ln.Text  = 'ln';
            H.lg.Text  = 'lg';
            H.inv.BackgroundColor = [0.96 0.96 0.96];
        end
    end

    function onDeg()
        deg = ~deg;
        if deg
            H.deg.Text = 'Deg';
        else
            H.deg.Text = 'Rad';
        end
        H.deg.BackgroundColor = [0.80 0.88 1.00];
    end

% ------------------- 显示刷新 -------------------

    function refresh()
        if showErr
            d.Value = '错误';
        elseif isempty(expr)
            d.Value = '0';
        else
            d.Value = strrep(strrep(expr, '*', '×'), '/', '÷');
        end
    end

end

% ==================== 以下为文件内局部函数 ====================

function tf = isdig(c)
% 判断字符是否为数字 0-9
tf = (c >= '0' && c <= '9');
end

function s = fmt(v)
% 把数值格式化成便于显示、又能被解析器读回的字符串
if isnan(v)
    s = 'NaN';
elseif isinf(v)
    s = 'Inf';
else
    s = sprintf('%.12g', v);
    if strcmp(s, '-0')
        s = '0';
    end
end
end

function y = myFactorial(x)
% 阶乘：非负整数用 factorial，其他情况退化为 gamma 函数
if x < 0
    error('阶乘的底数不能为负');
end
if abs(x - round(x)) < 1e-10
    if round(x) > 170
        error('数值过大');
    end
    y = factorial(round(x));
else
    y = gamma(x + 1);
end
end

function y = applyFunc(name, x, deg)
% 按函数名求值，三角函数在这里处理角度/弧度
switch lower(name)
    case 'sin'
        if deg, x = deg2rad(x); end
        y = sin(x);
    case 'cos'
        if deg, x = deg2rad(x); end
        y = cos(x);
    case 'tan'
        if deg, x = deg2rad(x); end
        y = tan(x);
    case 'asin'
        y = asin(x);
        if deg, y = rad2deg(y); end
    case 'acos'
        y = acos(x);
        if deg, y = rad2deg(y); end
    case 'atan'
        y = atan(x);
        if deg, y = rad2deg(y); end
    case {'ln', 'log'}
        y = log(x);
    case {'lg', 'log10'}
        y = log10(x);
    case 'sqrt'
        y = sqrt(x);
    case 'cbrt'
        y = nthroot(x, 3);
    case 'exp'
        y = exp(x);
    otherwise
        error(['未知函数: ' name]);
end
end

function v = evalExpr(s, deg)
% 表达式求值：递归下降，支持 + - * / ^、括号、一元负号、
% 阶乘 ! 与百分号 % 作为后缀、以及 pi/e 和各类函数。
% 不使用 eval，避免执行任意代码。

idx = 1;            % 当前扫描位置
n   = numel(s);

v = parseExpr();
skipWS();
if idx <= n
    error('表达式有误');
end

    function v = parseExpr()
        % expr := term (('+'|'-') term)*
        v = parseTerm();
        while true
            skipWS();
            if idx <= n && (s(idx) == '+' || s(idx) == '-')
                op = s(idx);
                idx = idx + 1;
                r = parseTerm();
                if op == '+'
                    v = v + r;
                else
                    v = v - r;
                end
            else
                break
            end
        end
    end

    function v = parseTerm()
        % term := unary (('*'|'/') unary)*
        v = parseUnary();
        while true
            skipWS();
            if idx <= n && (s(idx) == '*' || s(idx) == '/')
                op = s(idx);
                idx = idx + 1;
                r = parseUnary();
                if op == '*'
                    v = v * r;
                else
                    if r == 0          % 除零：保留符号，交给上层判断
                        if v == 0
                            v = NaN;
                        else
                            v = sign(v) * Inf;
                        end
                    else
                        v = v / r;
                    end
                end
            else
                break
            end
        end
    end

    function v = parseUnary()
        % 处理一元正负号
        skipWS();
        if idx <= n && (s(idx) == '-' || s(idx) == '+')
            op = s(idx);
            idx = idx + 1;
            v = parseUnary();
            if op == '-'
                v = -v;
            end
        else
            v = parsePower();
        end
    end

    function v = parsePower()
        % 幂运算右结合：2^3^2 = 2^(3^2)
        base = parsePostfix();
        skipWS();
        if idx <= n && s(idx) == '^'
            idx = idx + 1;
            e = parseUnary();
            v = base ^ e;
        else
            v = base;
        end
    end

    function v = parsePostfix()
        % 处理后缀阶乘和百分号
        v = parsePrimary();
        while true
            skipWS();
            if idx <= n && s(idx) == '!'
                idx = idx + 1;
                v = myFactorial(v);
            elseif idx <= n && s(idx) == '%'
                idx = idx + 1;
                v = v / 100;
            else
                break
            end
        end
    end

    function v = parsePrimary()
        % 数字、常数、函数调用、括号
        skipWS();
        if idx > n
            error('表达式不完整');
        end
        c = s(idx);

        if c == '('
            idx = idx + 1;
            v = parseExpr();
            skipWS();
            if idx > n || s(idx) ~= ')'
                error('括号不匹配');
            end
            idx = idx + 1;
            return
        end

        if isletter(c)
            j = idx;
            while j <= n && isletter(s(j))
                j = j + 1;
            end
            name = s(idx:j-1);
            idx  = j;

            if strcmpi(name, 'pi')
                v = pi;
                return
            elseif strcmpi(name, 'e')
                v = exp(1);
                return
            end

            skipWS();
            if idx <= n && s(idx) == '('
                idx = idx + 1;
                arg = parseExpr();
                skipWS();
                if idx > n || s(idx) ~= ')'
                    error('缺少右括号');
                end
                idx = idx + 1;
                v = applyFunc(name, arg, deg);
            else
                error(['未知符号: ' name]);
            end
            return
        end

        j = idx;
        while j <= n && (isdig(s(j)) || s(j) == '.')
            j = j + 1;
        end
        if j == idx
            error(['非法字符: ' c]);
        end
        v = str2double(s(idx:j-1));
        if isnan(v)
            error('数字格式错误');
        end
        idx = j;
    end

    function skipWS()
        while idx <= n && s(idx) == ' '
            idx = idx + 1;
        end
    end

end
