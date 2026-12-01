const crypto = require('crypto');

const starterQuizzes = [
  {
    seedKey: 'programming-fundamentals',
    title: 'Programming Fundamentals',
    subject: 'Programming',
    description: 'Review variables, control flow, functions, and core programming concepts.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      ['Which value type is typically used for a true or false value?', ['Integer', 'Boolean', 'Float', 'Character'], 1, 'A Boolean represents one of two values: true or false.'],
      ['What does a loop do?', ['Stores a file', 'Repeats a block of statements', 'Declares a database', 'Encrypts a password'], 1, 'A loop repeats a statement or block while a condition is met or for a defined range.'],
      ['Which construct selects one of several named code paths?', ['Switch statement', 'For loop', 'Class field', 'Foreign key'], 0, 'A switch statement dispatches execution based on one or more matching values.'],
      ['What is a function parameter?', ['A value supplied to a function', 'A database table', 'An operating-system process', 'A network packet'], 0, 'A parameter is an input declared by a function and supplied when it is called.'],
      ['Which operator normally tests two values for equality in JavaScript?', ['=', '== or ===', '++', '&&'], 1, 'JavaScript uses == or === for equality comparisons, with === performing strict comparison.'],
    ],
  },
  {
    seedKey: 'object-oriented-programming',
    title: 'Object-Oriented Programming',
    subject: 'Programming',
    description: 'Practice classes, inheritance, encapsulation, polymorphism, and abstraction.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['What is encapsulation?', ['Restricting and organizing access to object state', 'Copying every object to disk', 'Connecting objects to a network', 'Removing methods'], 0, 'Encapsulation protects internal object state and exposes controlled behavior through methods or properties.'],
      ['What relationship is commonly represented by inheritance?', ['is-a', 'has-many', 'many-to-many', 'network-hop'], 0, 'Inheritance expresses an is-a relationship between a subclass and a superclass.'],
      ['What does polymorphism allow?', ['Related types to provide their own implementations', 'All variables to become constants', 'Compilation without classes', 'One type to have only one method'], 0, 'Polymorphism lets operations be expressed generally while behaving according to the concrete object type.'],
      ['Which concept hides implementation details behind a simplified interface?', ['Abstraction', 'Duplication', 'Recursion', 'Normalization'], 0, 'Abstraction exposes essential operations while hiding lower-level implementation details.'],
      ['A constructor is primarily used to:', ['Initialize an object', 'Delete an object', 'Serialize a database', 'Draw a UI screen'], 0, 'Constructors initialize newly created object instances and their required state.'],
    ],
  },
  {
    seedKey: 'database-management-systems',
    title: 'Database Management Systems',
    subject: 'Databases',
    description: 'Review relational databases, transactions, keys, normalization, and integrity.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['What uniquely identifies a row in a relational table?', ['A primary key', 'A WHERE clause', 'An index only', 'A database view'], 0, 'A primary key uniquely identifies each row and does not allow NULL values.'],
      ['What is referential integrity?', ['Valid relationships between foreign and primary keys', 'Fast disk access', 'A backup schedule', 'Table sorting'], 0, 'Referential integrity ensures foreign-key values reference valid related rows.'],
      ['What does normalization primarily reduce?', ['Redundant and inconsistent data', 'CPU cache size', 'Network bandwidth', 'Source files'], 0, 'Normalization organizes data to reduce redundancy and update anomalies.'],
      ['Which property is not part of ACID?', ['Atomicity', 'Consistency', 'Isolation', 'Availability'], 3, 'ACID means Atomicity, Consistency, Isolation, and Durability. Availability is not one of these properties.'],
      ['Which SQL statement changes existing rows?', ['UPDATE', 'CREATE', 'GRANT', 'SHOW'], 0, 'UPDATE modifies values in existing table rows.'],
    ],
  },
  {
    seedKey: 'sql-fundamentals',
    title: 'SQL Fundamentals',
    subject: 'Databases',
    description: 'Practice SELECT, filtering, joins, grouping, and basic SQL query design.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      ['Which clause filters rows after a SELECT query is produced?', ['WHERE', 'FROM', 'SELECT', 'CREATE'], 0, 'WHERE filters rows before grouping or result construction.'],
      ['Which JOIN returns matching rows from both joined tables?', ['INNER JOIN', 'CROSS JOIN', 'FULL TABLE scan', 'UNION ALL'], 0, 'An INNER JOIN returns rows having matches in both tables.'],
      ['Which function counts rows or values in a group?', ['COUNT', 'LEN', 'AVGONLY', 'ROUNDALL'], 0, 'COUNT returns the number of rows or non-NULL values supplied to it.'],
      ['Which clause groups rows with a common value?', ['GROUP BY', 'ORDER BY', 'HAVING ONLY', 'DISTINCT'], 0, 'GROUP BY combines rows sharing one or more column values for aggregate calculations.'],
      ['Which clause sorts the final result?', ['ORDER BY', 'GROUP BY', 'WHERE', 'JOIN'], 0, 'ORDER BY sorts query results by one or more expressions.'],
    ],
  },
  {
    seedKey: 'computer-networking',
    title: 'Computer Networking',
    subject: 'Networking',
    description: 'Test addressing, protocols, devices, ports, and transport fundamentals.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['Which protocol provides reliable, ordered byte streams?', ['TCP', 'UDP', 'ARP', 'DHCP'], 0, 'TCP provides reliable, ordered, connection-oriented transport.'],
      ['Which device forwards packets between IP networks?', ['Router', 'Switch', 'Hub', 'Repeater'], 0, 'A router forwards packets between networks using IP routing tables.'],
      ['What is the default secure web port in HTTPS URLs?', ['443', '21', '25', '110'], 0, 'HTTPS commonly uses TCP port 443.'],
      ['Which protocol resolves a domain name to an IP address?', ['DNS', 'SMTP', 'FTP', 'SNMP'], 0, 'DNS translates domain names into IP addresses and other resource records.'],
      ['Which layer provides end-to-end transport in the TCP/IP model?', ['Transport', 'Application', 'Link', 'Physical'], 0, 'The transport layer provides communication services such as TCP and UDP.'],
    ],
  },
  {
    seedKey: 'web-development',
    title: 'Web Development',
    subject: 'Web Development',
    description: 'Review HTTP, browsers, APIs, responsive pages, and web application architecture.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['Which HTTP method is commonly used to create a resource?', ['POST', 'GET', 'HEAD', 'TRACE'], 0, 'POST is commonly used to submit a new resource or perform a create operation.'],
      ['Which status code means a resource was successfully created?', ['201', '204', '304', '401'], 0, 'HTTP 201 Created indicates successful resource creation.'],
      ['What does CORS control?', ['Browser access across origins', 'Database permissions', 'DNS caching', 'Image compression'], 0, 'CORS is a browser security mechanism for cross-origin resource requests.'],
      ['Which format is most commonly used for REST API JSON responses?', ['JSON', 'PDF', 'CSV only', 'Binary bitmap'], 0, 'REST APIs commonly exchange structured data using JSON.'],
      ['Which HTTP status means authentication is missing or invalid?', ['401', '200', '301', '422'], 0, '401 Unauthorized indicates missing or invalid authentication credentials.'],
    ],
  },
  {
    seedKey: 'html-css-javascript',
    title: 'HTML, CSS, and JavaScript',
    subject: 'Web Development',
    description: 'Check semantic HTML, CSS layout, events, and browser JavaScript basics.',
    difficulty: 'Beginner',
    minutes: 15,
    questions: [
      ['Which HTML element represents a primary page section or region?', ['section', 'br', 'meta', 'link'], 0, 'The semantic section element groups related content in a page.'],
      ['Which CSS property changes a flex container direction?', ['flex-direction', 'font-size', 'border-style', 'text-align'], 0, 'flex-direction controls the main axis direction of flex items.'],
      ['Which JavaScript method adds an item to the end of an array?', ['push', 'pop', 'shift', 'concat'], 0, 'push appends one or more items to the end of an array.'],
      ['Which DOM event fires after a button is activated by a click?', ['click', 'loadfile', 'query', 'serialize'], 0, 'The click event fires when a button or clickable element is activated.'],
      ['Which HTML attribute gives an input a useful screen-reader label?', ['aria-label or associated label', 'width', 'border', 'align'], 0, 'A label element or ARIA labeling attribute provides an accessible name.'],
    ],
  },
  {
    seedKey: 'computer-systems-architecture',
    title: 'Computer Systems and Architecture',
    subject: 'Computer Systems',
    description: 'Review CPU, memory, instruction execution, buses, and storage concepts.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['Which component executes instructions?', ['CPU', 'Keyboard', 'Monitor', 'Printer'], 0, 'The central processing unit fetches, decodes, and executes instructions.'],
      ['Which memory is fastest but smallest in the typical hierarchy?', ['CPU registers', 'Hard disk', 'Optical media', 'Tape'], 0, 'Registers are the fastest and smallest memory located in or immediately associated with the CPU.'],
      ['What does RAM provide?', ['Temporary volatile working memory', 'Permanent only archival storage', 'Network addressing', 'A compiler'], 0, 'RAM provides temporary data and instruction storage while a computer is running.'],
      ['What is a machine instruction?', ['A binary operation understood by a processor', 'A user interface dialog', 'A database transaction', 'A network cable'], 0, 'Machine instructions are binary encodings that specify operations for a processor.'],
      ['Which cache level is typically closest to a CPU core?', ['L1', 'L3', 'Disk cache', 'Network cache'], 0, 'L1 cache is generally the smallest and closest cache level to a CPU core.'],
    ],
  },
  {
    seedKey: 'data-structures-algorithms',
    title: 'Data Structures and Algorithms',
    subject: 'Computer Science',
    description: 'Practice stacks, queues, trees, graphs, searching, and complexity.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['Which data structure follows LIFO behavior?', ['Stack', 'Queue', 'Graph', 'Hash table'], 0, 'A stack removes the most recently added item first: last in, first out.'],
      ['Which data structure follows FIFO behavior?', ['Queue', 'Stack', 'Binary tree', 'Heap'], 0, 'A queue removes the oldest inserted item first: first in, first out.'],
      ['What is the average lookup complexity of a well-implemented hash table?', ['O(1)', 'O(log n)', 'O(n)', 'O(n log n)'], 0, 'Hash-table lookups average constant time, although worst-case behavior can degrade.'],
      ['Binary search requires which property?', ['Sorted data', 'A linked list', 'No duplicate values', 'A cycle'], 0, 'Binary search repeatedly halves a sorted search interval.'],
      ['Which traversal visits a binary tree in left, root, right order?', ['In-order', 'Pre-order', 'Post-order', 'Level reverse'], 0, 'In-order traversal visits the left subtree, the node, and then the right subtree.'],
    ],
  },
  {
    seedKey: 'software-engineering',
    title: 'Software Engineering',
    subject: 'Software Engineering',
    description: 'Test requirements, testing, version control, design, and maintainable development.',
    difficulty: 'Intermediate',
    minutes: 15,
    questions: [
      ['What is the purpose of unit testing?', ['Verify a small unit behaves as specified', 'Deploy every server', 'Replace requirements', 'Encrypt source code'], 0, 'Unit tests isolate and verify small pieces of implementation behavior.'],
      ['Which practice manages source-code changes and history?', ['Version control', 'Load balancing', 'Normalization', 'Packet sniffing'], 0, 'Version-control systems track revisions, authorship, and branches.'],
      ['What is a functional requirement?', ['A behavior the system must provide', 'A programming language preference', 'A server port', 'A screen color'], 0, 'A functional requirement describes a system behavior or capability.'],
      ['What is regression testing intended to find?', ['New failures in previously working behavior', 'Only syntax errors', 'Database passwords', 'Network cables'], 0, 'Regression testing checks that changes have not broken existing behavior.'],
      ['Which artifact describes how system components interact?', ['Architecture or design document', 'Compiler binary', 'Database backup only', 'User password'], 0, 'Architecture and design documents communicate structure and component interactions.'],
    ],
  },
];

async function seedStarterQuizzes(pool, ownerId) {
  for (const quiz of starterQuizzes) {
    const [existing] = await pool.execute(
      'SELECT id FROM synq_quizzes WHERE title=? AND subject=? LIMIT 1',
      [quiz.title, quiz.subject],
    );
    if (existing.length) continue;

    const connection = await pool.getConnection();
    try {
      await connection.beginTransaction();
      const [ownerCheck] = await connection.execute(
        'SELECT id FROM synq_quizzes WHERE title=? AND subject=? LIMIT 1',
        [quiz.title, quiz.subject],
      );
      if (ownerCheck.length) {
        await connection.commit();
        continue;
      }
      const quizId = crypto.randomUUID();
      await connection.execute(
        `INSERT INTO synq_quizzes
         (id, owner_id, title, subject, difficulty, time_limit_minutes, published)
         VALUES (?, ?, ?, ?, ?, ?, 1)`,
        [quizId, ownerId, quiz.title, quiz.subject, quiz.difficulty, quiz.minutes],
      );
      for (let index = 0; index < quiz.questions.length; index += 1) {
        const [prompt, options, correctOption, explanation] = quiz.questions[index];
        await connection.execute(
          `INSERT INTO synq_quiz_questions
           (id, quiz_id, position, prompt, explanation, options, correct_option)
           VALUES (?, ?, ?, ?, ?, ?, ?)`,
          [crypto.randomUUID(), quizId, index + 1, prompt, explanation,
            JSON.stringify(options), correctOption],
        );
      }
      await connection.commit();
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
  }
}

module.exports = { starterQuizzes, seedStarterQuizzes };
