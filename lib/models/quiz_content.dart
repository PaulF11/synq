class QuizQuestionContent {
  const QuizQuestionContent({
    required this.prompt,
    required this.options,
    required this.correctOption,
    required this.explanation,
  });

  final String prompt;
  final List<String> options;
  final int correctOption;
  final String explanation;
}

class StarterQuizContent {
  const StarterQuizContent({
    required this.title,
    required this.subject,
    required this.description,
    required this.difficulty,
    required this.minutes,
    required this.questions,
  });

  final String title;
  final String subject;
  final String description;
  final String difficulty;
  final int minutes;
  final List<QuizQuestionContent> questions;
}

const starterQuizContent = <StarterQuizContent>[
  StarterQuizContent(
    title: 'Programming Fundamentals',
    subject: 'Programming',
    description:
        'Variables, control flow, functions, and core programming concepts.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which value type is typically used for true or false?',
        options: ['Integer', 'Boolean', 'Float', 'Character'],
        correctOption: 1,
        explanation: 'A Boolean represents true or false.',
      ),
      QuizQuestionContent(
        prompt: 'What does a loop do?',
        options: [
          'Stores a file',
          'Repeats a block of statements',
          'Declares a database',
          'Encrypts a password',
        ],
        correctOption: 1,
        explanation:
            'A loop repeats statements while a condition is met or for a defined range.',
      ),
      QuizQuestionContent(
        prompt: 'Which construct selects one of several named code paths?',
        options: ['Switch statement', 'For loop', 'Class field', 'Foreign key'],
        correctOption: 0,
        explanation:
            'A switch statement dispatches execution based on matching values.',
      ),
      QuizQuestionContent(
        prompt: 'What is a function parameter?',
        options: [
          'A value supplied to a function',
          'A database table',
          'An operating-system process',
          'A network packet',
        ],
        correctOption: 0,
        explanation: 'A parameter is an input declared by a function.',
      ),
      QuizQuestionContent(
        prompt:
            'Which JavaScript operator performs strict equality comparison?',
        options: ['=', '===', '++', '&&'],
        correctOption: 1,
        explanation:
            'JavaScript === compares values without applying type coercion.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Object-Oriented Programming',
    subject: 'Programming',
    description:
        'Classes, inheritance, encapsulation, polymorphism, and abstraction.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'What is encapsulation?',
        options: [
          'Restricting and organizing access to object state',
          'Copying every object to disk',
          'Connecting objects to a network',
          'Removing methods',
        ],
        correctOption: 0,
        explanation:
            'Encapsulation protects internal state and exposes controlled behavior.',
      ),
      QuizQuestionContent(
        prompt: 'What relationship is commonly represented by inheritance?',
        options: ['is-a', 'has-many', 'many-to-many', 'network-hop'],
        correctOption: 0,
        explanation: 'Inheritance expresses an is-a relationship.',
      ),
      QuizQuestionContent(
        prompt: 'What does polymorphism allow?',
        options: [
          'Related types to provide their own implementations',
          'All variables to become constants',
          'Compilation without classes',
          'One type to have only one method',
        ],
        correctOption: 0,
        explanation:
            'Polymorphism lets operations behave according to the concrete object type.',
      ),
      QuizQuestionContent(
        prompt:
            'Which concept hides implementation details behind a simplified interface?',
        options: ['Abstraction', 'Duplication', 'Recursion', 'Normalization'],
        correctOption: 0,
        explanation: 'Abstraction hides lower-level implementation details.',
      ),
      QuizQuestionContent(
        prompt: 'A constructor is primarily used to:',
        options: [
          'Initialize an object',
          'Delete an object',
          'Serialize a database',
          'Draw a UI screen',
        ],
        correctOption: 0,
        explanation: 'Constructors initialize newly created object instances.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Database Management Systems',
    subject: 'Databases',
    description:
        'Relational databases, transactions, keys, normalization, and integrity.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'What uniquely identifies a row in a relational table?',
        options: [
          'A primary key',
          'A WHERE clause',
          'An index only',
          'A database view',
        ],
        correctOption: 0,
        explanation: 'A primary key uniquely identifies each row.',
      ),
      QuizQuestionContent(
        prompt: 'What is referential integrity?',
        options: [
          'Valid relationships between foreign and primary keys',
          'Fast disk access',
          'A backup schedule',
          'Table sorting',
        ],
        correctOption: 0,
        explanation:
            'Referential integrity ensures foreign keys reference valid rows.',
      ),
      QuizQuestionContent(
        prompt: 'What does normalization primarily reduce?',
        options: [
          'Redundant and inconsistent data',
          'CPU cache size',
          'Network bandwidth',
          'Source files',
        ],
        correctOption: 0,
        explanation: 'Normalization reduces redundancy and update anomalies.',
      ),
      QuizQuestionContent(
        prompt: 'Which property is not part of ACID?',
        options: ['Atomicity', 'Consistency', 'Isolation', 'Availability'],
        correctOption: 3,
        explanation:
            'ACID is Atomicity, Consistency, Isolation, and Durability.',
      ),
      QuizQuestionContent(
        prompt: 'Which SQL statement changes existing rows?',
        options: ['UPDATE', 'CREATE', 'GRANT', 'SHOW'],
        correctOption: 0,
        explanation: 'UPDATE modifies existing table rows.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'SQL Fundamentals',
    subject: 'Databases',
    description:
        'SELECT, filtering, joins, grouping, and basic SQL query design.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which clause filters rows in a query?',
        options: ['WHERE', 'FROM', 'SELECT', 'CREATE'],
        correctOption: 0,
        explanation:
            'WHERE filters rows before grouping or final result construction.',
      ),
      QuizQuestionContent(
        prompt: 'Which JOIN returns matching rows from both tables?',
        options: ['INNER JOIN', 'CROSS JOIN', 'Table scan', 'UNION ALL'],
        correctOption: 0,
        explanation: 'An INNER JOIN returns rows with matches in both tables.',
      ),
      QuizQuestionContent(
        prompt: 'Which function counts rows or values?',
        options: ['COUNT', 'LEN', 'AVGONLY', 'ROUNDALL'],
        correctOption: 0,
        explanation: 'COUNT returns the number of rows or non-NULL values.',
      ),
      QuizQuestionContent(
        prompt: 'Which clause groups rows with a common value?',
        options: ['GROUP BY', 'ORDER BY', 'HAVING ONLY', 'DISTINCT'],
        correctOption: 0,
        explanation: 'GROUP BY combines rows sharing values for aggregates.',
      ),
      QuizQuestionContent(
        prompt: 'Which clause sorts the final result?',
        options: ['ORDER BY', 'GROUP BY', 'WHERE', 'JOIN'],
        correctOption: 0,
        explanation: 'ORDER BY sorts query results.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Computer Networking',
    subject: 'Networking',
    description:
        'Addressing, protocols, devices, ports, and transport fundamentals.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which protocol provides reliable ordered byte streams?',
        options: ['TCP', 'UDP', 'ARP', 'DHCP'],
        correctOption: 0,
        explanation:
            'TCP provides reliable, ordered, connection-oriented transport.',
      ),
      QuizQuestionContent(
        prompt: 'Which device forwards packets between IP networks?',
        options: ['Router', 'Switch', 'Hub', 'Repeater'],
        correctOption: 0,
        explanation:
            'A router forwards packets between networks using routing tables.',
      ),
      QuizQuestionContent(
        prompt: 'What is the default HTTPS port?',
        options: ['443', '21', '25', '110'],
        correctOption: 0,
        explanation: 'HTTPS commonly uses TCP port 443.',
      ),
      QuizQuestionContent(
        prompt: 'Which protocol resolves a domain name to an IP address?',
        options: ['DNS', 'SMTP', 'FTP', 'SNMP'],
        correctOption: 0,
        explanation: 'DNS translates domain names into IP addresses.',
      ),
      QuizQuestionContent(
        prompt: 'Which layer provides end-to-end transport in TCP/IP?',
        options: ['Transport', 'Application', 'Link', 'Physical'],
        correctOption: 0,
        explanation:
            'The transport layer provides TCP and UDP communication services.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Web Development',
    subject: 'Web Development',
    description:
        'HTTP, browsers, APIs, responsive pages, and web application architecture.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which HTTP method commonly creates a resource?',
        options: ['POST', 'GET', 'HEAD', 'TRACE'],
        correctOption: 0,
        explanation: 'POST is commonly used to create or submit a resource.',
      ),
      QuizQuestionContent(
        prompt: 'Which status code means a resource was created?',
        options: ['201', '204', '304', '401'],
        correctOption: 0,
        explanation: 'HTTP 201 indicates successful resource creation.',
      ),
      QuizQuestionContent(
        prompt: 'What does CORS control?',
        options: [
          'Browser access across origins',
          'Database permissions',
          'DNS caching',
          'Image compression',
        ],
        correctOption: 0,
        explanation:
            'CORS is a browser security mechanism for cross-origin requests.',
      ),
      QuizQuestionContent(
        prompt: 'Which format is commonly used by REST APIs?',
        options: ['JSON', 'PDF', 'CSV only', 'Bitmap'],
        correctOption: 0,
        explanation: 'REST APIs commonly exchange structured JSON data.',
      ),
      QuizQuestionContent(
        prompt: 'Which HTTP status means authentication is missing or invalid?',
        options: ['401', '200', '301', '422'],
        correctOption: 0,
        explanation:
            '401 Unauthorized indicates missing or invalid authentication.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'HTML, CSS, and JavaScript',
    subject: 'Web Development',
    description:
        'Semantic HTML, CSS layout, events, and browser JavaScript basics.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which HTML element represents a primary page section?',
        options: ['section', 'br', 'meta', 'link'],
        correctOption: 0,
        explanation: 'section is a semantic grouping element.',
      ),
      QuizQuestionContent(
        prompt: 'Which CSS property changes flex container direction?',
        options: ['flex-direction', 'font-size', 'border-style', 'text-align'],
        correctOption: 0,
        explanation: 'flex-direction controls the flex main axis.',
      ),
      QuizQuestionContent(
        prompt: 'Which JavaScript method appends an array item?',
        options: ['push', 'pop', 'shift', 'concat'],
        correctOption: 0,
        explanation: 'push appends items to an array.',
      ),
      QuizQuestionContent(
        prompt: 'Which DOM event fires after a button is activated?',
        options: ['click', 'loadfile', 'query', 'serialize'],
        correctOption: 0,
        explanation: 'The click event fires when a button is activated.',
      ),
      QuizQuestionContent(
        prompt: 'Which HTML feature provides an accessible input name?',
        options: ['Associated label or aria-label', 'width', 'border', 'align'],
        correctOption: 0,
        explanation:
            'Labels and ARIA names make controls understandable to assistive technologies.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Computer Systems and Architecture',
    subject: 'Computer Systems',
    description:
        'CPU, memory, instruction execution, buses, and storage concepts.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which component executes instructions?',
        options: ['CPU', 'Keyboard', 'Monitor', 'Printer'],
        correctOption: 0,
        explanation: 'The CPU fetches, decodes, and executes instructions.',
      ),
      QuizQuestionContent(
        prompt: 'Which memory is fastest and smallest in the hierarchy?',
        options: ['CPU registers', 'Hard disk', 'Optical media', 'Tape'],
        correctOption: 0,
        explanation:
            'Registers are the fastest and smallest storage in the hierarchy.',
      ),
      QuizQuestionContent(
        prompt: 'What does RAM provide?',
        options: [
          'Temporary volatile working memory',
          'Permanent archival storage',
          'Network addressing',
          'A compiler',
        ],
        correctOption: 0,
        explanation: 'RAM stores data and instructions while a system runs.',
      ),
      QuizQuestionContent(
        prompt: 'What is a machine instruction?',
        options: [
          'A binary operation understood by a processor',
          'A UI dialog',
          'A database transaction',
          'A network cable',
        ],
        correctOption: 0,
        explanation:
            'Machine instructions are processor-understood binary operations.',
      ),
      QuizQuestionContent(
        prompt: 'Which cache level is typically closest to a CPU core?',
        options: ['L1', 'L3', 'Disk cache', 'Network cache'],
        correctOption: 0,
        explanation: 'L1 cache is usually closest to a CPU core.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Data Structures and Algorithms',
    subject: 'Computer Science',
    description: 'Stacks, queues, trees, graphs, searching, and complexity.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'Which structure follows LIFO behavior?',
        options: ['Stack', 'Queue', 'Graph', 'Hash table'],
        correctOption: 0,
        explanation: 'A stack is last in, first out.',
      ),
      QuizQuestionContent(
        prompt: 'Which structure follows FIFO behavior?',
        options: ['Queue', 'Stack', 'Binary tree', 'Heap'],
        correctOption: 0,
        explanation: 'A queue is first in, first out.',
      ),
      QuizQuestionContent(
        prompt: 'What is average lookup complexity for a hash table?',
        options: ['O(1)', 'O(log n)', 'O(n)', 'O(n log n)'],
        correctOption: 0,
        explanation: 'Well-distributed hash lookups average constant time.',
      ),
      QuizQuestionContent(
        prompt: 'Binary search requires:',
        options: ['Sorted data', 'A linked list', 'No duplicates', 'A cycle'],
        correctOption: 0,
        explanation:
            'Binary search repeatedly halves a sorted search interval.',
      ),
      QuizQuestionContent(
        prompt: 'Which traversal is left, root, right?',
        options: ['In-order', 'Pre-order', 'Post-order', 'Level reverse'],
        correctOption: 0,
        explanation: 'In-order visits left, root, then right.',
      ),
    ],
  ),
  StarterQuizContent(
    title: 'Software Engineering',
    subject: 'Software Engineering',
    description:
        'Requirements, testing, version control, design, and maintainability.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      QuizQuestionContent(
        prompt: 'What is the purpose of unit testing?',
        options: [
          'Verify a small unit behaves as specified',
          'Deploy every server',
          'Replace requirements',
          'Encrypt source code',
        ],
        correctOption: 0,
        explanation:
            'Unit tests isolate and verify small implementation units.',
      ),
      QuizQuestionContent(
        prompt: 'Which practice manages source-code history?',
        options: [
          'Version control',
          'Load balancing',
          'Normalization',
          'Packet sniffing',
        ],
        correctOption: 0,
        explanation: 'Version control tracks revisions and authorship.',
      ),
      QuizQuestionContent(
        prompt: 'What is a functional requirement?',
        options: [
          'A behavior the system must provide',
          'A programming-language preference',
          'A server port',
          'A screen color',
        ],
        correctOption: 0,
        explanation: 'Functional requirements describe system behavior.',
      ),
      QuizQuestionContent(
        prompt: 'Regression testing is intended to find:',
        options: [
          'New failures in previously working behavior',
          'Only syntax errors',
          'Database passwords',
          'Network cables',
        ],
        correctOption: 0,
        explanation: 'Regression tests check existing behavior after changes.',
      ),
      QuizQuestionContent(
        prompt: 'Which artifact describes component interactions?',
        options: [
          'Architecture or design document',
          'Compiler binary',
          'Database backup only',
          'User password',
        ],
        correctOption: 0,
        explanation:
            'Architecture documents communicate system structure and interactions.',
      ),
    ],
  ),
];
